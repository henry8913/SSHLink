import 'dart:async';
import 'dart:convert';
import 'dart:io' show GZipCodec;

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/services.dart';

/// Result of preparing a persistent shell on a remote host.
class TmuxSetup {
  const TmuxSetup({this.command, this.note});

  /// Shell-escaped tmux command, or null when tmux cannot be provided.
  final String? command;

  /// Message to show in the terminal when persistence cannot be enabled.
  final String? note;

  bool get available => command != null;
}

/// Makes tmux available on the remote host without any manual setup.
///
/// Linux and macOS hosts get a statically linked tmux build uploaded to
/// `~/.sshlink/bin/tmux` the first time they are used. Hosts that already have
/// tmux keep using their own package. Windows OpenSSH has no multiplexer, so it
/// returns an explanatory note instead.
class TmuxProvisioner {
  const TmuxProvisioner._();

  static const _assets = <String, String>{
    'linux|aarch64': 'assets/tmux/tmux-linux-arm64.gz',
    'linux|arm64': 'assets/tmux/tmux-linux-arm64.gz',
    'linux|x86_64': 'assets/tmux/tmux-linux-x86_64.gz',
    'linux|amd64': 'assets/tmux/tmux-linux-x86_64.gz',
    'darwin|arm64': 'assets/tmux/tmux-macos-arm64.gz',
    'darwin|x86_64': 'assets/tmux/tmux-macos-x86_64.gz',
  };

  /// Asset bundled for an OS/architecture pair, or null when no build exists.
  static String? assetForPlatform(String os, String arch) =>
      _assets['${os.trim().toLowerCase()}|${arch.trim().toLowerCase()}'];

  static const _installHint = 'sudo apt install tmux  ·  sudo dnf install tmux  ·  brew install tmux';

  static Future<TmuxSetup> prepare(
    SSHClient client, {
    void Function(String message)? log,
  }) async {
    try {
      // `uname` is the cheapest way to tell a POSIX login shell from the
      // cmd.exe/PowerShell shells used by Windows OpenSSH.
      final os = (await _run(client, 'uname -s', stderr: false)).trim().toLowerCase();
      if (os.isEmpty || os.contains('mingw') || os.contains('msys') || os.contains('cygwin')) {
        return const TmuxSetup(
          note: 'Windows hosts have no session multiplexer: the tab reconnects after a pause, '
              'but commands running on the server stop when the connection closes.',
        );
      }

      final existing = (await _run(client, 'command -v tmux 2>/dev/null || true')).trim();
      if (existing.isNotEmpty) return const TmuxSetup(command: 'tmux');

      final arch = (await _run(client, 'uname -m 2>/dev/null || echo unknown')).trim().toLowerCase();
      final home = (await _run(client, r'printf %s "$HOME"')).trim();

      if (home.isEmpty) {
        return const TmuxSetup(note: 'Cannot find the home directory on this host. $_installHint');
      }

      final path = '$home/.sshlink/bin/tmux';
      final quoted = _quote(path);
      if (await _works(client, quoted)) return TmuxSetup(command: quoted);

      final asset = assetForPlatform(os, arch);
      if (asset == null) {
        return const TmuxSetup(
          note: 'Persistent sessions need tmux on this processor. Install it once: $_installHint',
        );
      }

      log?.call('Setting up persistent sessions (first time only)…');
      final data = await _decompress(asset);
      await _upload(client, data, path);
      await _run(client, 'chmod 755 $quoted 2>/dev/null || true');
      if (await _works(client, quoted)) {
        log?.call('Persistent sessions enabled. Reconnecting restores this shell.');
        return TmuxSetup(command: quoted);
      }
    } catch (_) {
      // Provisioning is best effort: a failed upload must never block SSH.
    }
    return const TmuxSetup(note: 'Could not enable persistent sessions on this host. $_installHint');
  }

  static Future<Uint8List> _decompress(String asset) async {
    final raw = await rootBundle.load(asset);
    return Uint8List.fromList(GZipCodec().decode(raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes)));
  }

  static Future<void> _upload(SSHClient client, Uint8List bytes, String path) async {
    final dir = path.substring(0, path.lastIndexOf('/'));
    await _run(client, 'mkdir -p ${_quote(dir)}');
    final sftp = await client.sftp();
    try {
      final file = await sftp.open(
        path,
        mode: SftpFileOpenMode.write | SftpFileOpenMode.create | SftpFileOpenMode.truncate,
      );
      try {
        const chunk = 96 * 1024;
        for (var offset = 0; offset < bytes.length; offset += chunk) {
          final end = offset + chunk < bytes.length ? offset + chunk : bytes.length;
          await file.writeBytes(Uint8List.sublistView(bytes, offset, end), offset: offset);
        }
      } finally {
        await file.close();
      }
    } finally {
      await sftp.close();
    }
  }

  static Future<bool> _works(SSHClient client, String quoted) async {
    try {
      final output = (await _run(client, '$quoted -V 2>/dev/null || true')).trim();
      return output.startsWith('tmux ');
    } catch (_) {
      return false;
    }
  }

  static Future<String> _run(SSHClient client, String command, {bool stderr = true}) async {
    final output = await client.run(command, stderr: stderr).timeout(const Duration(seconds: 15));
    return utf8.decode(output, allowMalformed: true);
  }

  static String _quote(String value) => "'${value.replaceAll("'", "'\\''")}'";
}
