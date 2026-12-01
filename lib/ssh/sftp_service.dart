import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:path_provider/path_provider.dart';

class RemoteEntry {
  const RemoteEntry({
    required this.name,
    required this.path,
    required this.isDirectory,
    required this.isSymlink,
    required this.size,
    required this.modifiedAt,
    required this.mode,
  });

  final String name;
  final String path;
  final bool isDirectory;
  final bool isSymlink;
  final int size;
  final DateTime? modifiedAt;
  final String mode;

  String get sizeLabel {
    if (isDirectory) return '—';
    return formatBytes(size);
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    const units = ['KB', 'MB', 'GB', 'TB'];
    var value = bytes / 1024;
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    return '${value.toStringAsFixed(value >= 100 ? 0 : value >= 10 ? 1 : 2)} ${units[unit]}';
  }
}

class SftpService {
  SftpService(this.client);

  final SSHClient client;
  SftpClient? _sftp;
  String? _home;

  Future<SftpClient> _ensure() async {
    final existing = _sftp;
    if (existing != null) return existing;
    final created = await client.sftp();
    _sftp = created;
    return created;
  }

  Future<String> home() async {
    if (_home != null) return _home!;
    try {
      final result = await client.run(r'printf %s "$HOME"');
      final home = String.fromCharCodes(result).trim();
      _home = home.isEmpty ? '/' : home;
    } catch (_) {
      _home = '/';
    }
    return _home!;
  }

  Future<List<RemoteEntry>> list(String path) async {
    final sftp = await _ensure();
    final names = await sftp.listdir(path);
    final entries = <RemoteEntry>[];
    for (final item in names) {
      if (item.filename == '.' || item.filename == '..') continue;
      final attr = item.attr;
      final mode = attr.mode;
      final fullPath = path == '/' ? '/${item.filename}' : '$path/${item.filename}';
      entries.add(RemoteEntry(
        name: item.filename,
        path: fullPath,
        isDirectory: mode?.type == SftpFileType.directory,
        isSymlink: mode?.type == SftpFileType.symbolicLink,
        size: attr.size ?? 0,
        modifiedAt: attr.modifyTime == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch((attr.modifyTime ?? 0) * 1000),
        mode: _formatMode(mode),
      ));
    }
    entries.sort((a, b) {
      if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return entries;
  }

  Future<void> mkdir(String path) async {
    final sftp = await _ensure();
    await sftp.mkdir(path);
  }

  Future<void> deleteFile(String path) async {
    final sftp = await _ensure();
    await sftp.remove(path);
  }

  Future<void> deleteDirectory(String path) async {
    final sftp = await _ensure();
    await sftp.rmdir(path);
  }

  Future<void> rename(String from, String to) async {
    final sftp = await _ensure();
    await sftp.rename(from, to);
  }

  Future<Uint8List> readBytes(String path, {int maxBytes = 512 * 1024}) async {
    final sftp = await _ensure();
    final file = await sftp.open(path, mode: SftpFileOpenMode.read);
    try {
      return await file.readBytes(length: maxBytes);
    } finally {
      await file.close();
    }
  }

  Future<String> readText(String path, {int maxBytes = 512 * 1024}) async {
    final bytes = await readBytes(path, maxBytes: maxBytes);
    return String.fromCharCodes(bytes.where((b) => b != 0));
  }

  Future<File> downloadToCache(String remotePath, String name, {void Function(int received)? onProgress}) async {
    final dir = await getTemporaryDirectory();
    final target = File('${dir.path}/${DateTime.now().millisecondsSinceEpoch}_$name');
    final sink = target.openWrite();
    final sftp = await _ensure();
    try {
      await sftp.download(remotePath, sink, onProgress: onProgress, closeDestination: true);
    } catch (_) {
      await sink.close();
      rethrow;
    }
    return target;
  }

  Future<void> uploadFile(String localPath, String remotePath, {void Function(int sent)? onProgress}) async {
    final sftp = await _ensure();
    final file = File(localPath);
    final total = await file.length();
    final remote = await sftp.open(
      remotePath,
      mode: SftpFileOpenMode.write | SftpFileOpenMode.create | SftpFileOpenMode.truncate,
    );
    var sent = 0;
    try {
      await for (final chunk in file.openRead()) {
        await remote.writeBytes(Uint8List.fromList(chunk), offset: sent);
        sent += chunk.length;
        onProgress?.call(sent);
      }
      if (total == 0) onProgress?.call(0);
    } finally {
      await remote.close();
    }
  }

  Future<void> createTextFile(String remotePath, String content) async {
    final sftp = await _ensure();
    final file = await sftp.open(
      remotePath,
      mode: SftpFileOpenMode.write | SftpFileOpenMode.create | SftpFileOpenMode.truncate,
    );
    try {
      await file.writeBytes(Uint8List.fromList(content.codeUnits));
    } finally {
      await file.close();
    }
  }

  Future<void> close() async {
    try {
      await _sftp?.close();
    } catch (_) {
      // The SSH connection may already be gone.
    }
  }

  static String _formatMode(SftpFileMode? mode) {
    if (mode == null) return '---------';
    final type = switch (mode.type) {
      SftpFileType.directory => 'd',
      SftpFileType.symbolicLink => 'l',
      SftpFileType.pipe => 'p',
      SftpFileType.socket => 's',
      _ => '-',
    };
    String bit(bool value, String char) => value ? char : '-';
    return '$type'
        '${bit(mode.userRead, 'r')}${bit(mode.userWrite, 'w')}${bit(mode.userExecute, 'x')}'
        '${bit(mode.groupRead, 'r')}${bit(mode.groupWrite, 'w')}${bit(mode.groupExecute, 'x')}'
        '${bit(mode.otherRead, 'r')}${bit(mode.otherWrite, 'w')}${bit(mode.otherExecute, 'x')}';
  }
}
