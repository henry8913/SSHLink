import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'remote_file_system.dart';

/// In-memory Linux filesystem used by the demo sandbox. It powers both the
/// simulated shell and the SFTP screen, so uploads, downloads and navigation
/// can be tried without a server.
class DemoFileSystem implements RemoteFileSystem {
  DemoFileSystem() {
    _seed();
  }

  final Map<String, List<String>> _dirs = <String, List<String>>{
    '/': ['home', 'etc', 'usr', 'var', 'tmp'],
    '/home': ['demo'],
    '/home/demo': [
      'Desktop',
      'Documents',
      'Downloads',
      'GitHub',
      'Music',
      'Pictures',
      'Public',
      'Templates',
      'Videos',
      'README.md',
      'deploy.sh',
      'notes.txt',
    ],
    '/home/demo/Desktop': ['welcome.txt'],
    '/home/demo/Documents': ['budget.md', 'todo.txt'],
    '/home/demo/Downloads': ['sshlink.apk'],
    '/home/demo/GitHub': ['sshlink', 'api'],
    '/home/demo/GitHub/sshlink': ['README.md', 'pubspec.yaml', 'lib'],
    '/home/demo/GitHub/sshlink/lib': ['main.dart', 'terminal.dart', 'store.dart'],
    '/home/demo/GitHub/api': ['server.py', 'requirements.txt'],
    '/home/demo/Music': ['playlist.m3u'],
    '/home/demo/Pictures': ['wallpaper.png'],
    '/home/demo/Public': ['share.txt'],
    '/home/demo/Templates': ['empty.txt'],
    '/home/demo/Videos': ['demo.mp4'],
    '/etc': ['os-release', 'hostname'],
    '/tmp': ['sshlink-demo.log'],
    '/var': ['log'],
    '/var/log': ['syslog'],
    '/usr': ['bin'],
  };

  final Map<String, Uint8List> _files = <String, Uint8List>{};

  void _seed() {
    void text(String path, String content) {
      _files[path] = Uint8List.fromList(utf8.encode(content));
    }

    text('/home/demo/README.md',
        '# SSHLink\n\nA fast, private SSH client with a local vault, SFTP,\ntunnels, tmux persistence, themes, fonts and AI commands.\n\nThis is the demo sandbox: change files, upload, download, rename.');
    text('/home/demo/notes.txt',
        'Remember: rotate the homelab deploy key next Friday.\nThe staging box lives behind the jump host.\nTry the AI bar and the command suggestions.');
    text('/home/demo/deploy.sh', '#!/usr/bin/env bash\nset -euo pipefail\necho "Deploying SSHLink demo..."\nsleep 1\necho "Done."\n');
    text('/home/demo/Desktop/welcome.txt', 'Welcome to the SSHLink demo.\nEverything here is local and simulated.\n');
    text('/home/demo/Documents/budget.md', '# Homelab budget\n\n- VPS ................ 5 EUR/month\n- Domain ............. 12 EUR/year\n');
    text('/home/demo/Documents/todo.txt', '- Test the tmux manager\n- Try a custom theme\n- Upload a file with SFTP\n');
    text('/home/demo/Public/share.txt', 'A shared note from the demo filesystem.\nNothing leaves the device.\n');
    text('/home/demo/Music/playlist.m3u', '#EXTM3U\nfocus.mp3\nrain.mp3\n');
    text('/home/demo/GitHub/sshlink/README.md', '# SSHLink\n\nFlutter SSH client with local vault, SFTP, tunnels and tmux.\n');
    text('/home/demo/GitHub/sshlink/pubspec.yaml', 'name: sshlink\ndescription: A fast, private SSH client.\nversion: 1.0.0+1\n');
    text('/home/demo/GitHub/sshlink/lib/main.dart', "void main() {\n  runApp(const SshLinkApp());\n}\n");
    text('/home/demo/GitHub/sshlink/lib/terminal.dart', '// Terminal session for the demo.\n');
    text('/home/demo/GitHub/sshlink/lib/store.dart', '// Encrypted local store.\n');
    text('/home/demo/GitHub/api/server.py',
        'from http.server import HTTPServer, SimpleHTTPRequestHandler\n\nHTTPServer(("0.0.0.0", 8080), SimpleHTTPRequestHandler).serve_forever()\n');
    text('/home/demo/GitHub/api/requirements.txt', 'fastapi==0.115.0\nuvicorn==0.32.0\n');
    text('/etc/os-release',
        'PRETTY_NAME="SSHLink Demo Linux 1.0"\nNAME="SSHLink Demo"\nVERSION_ID="1.0"\nID=sshlink\n');
    text('/etc/hostname', 'sshlink-demo\n');
    text('/tmp/sshlink-demo.log', 'demo sandbox started\n');
    text('/var/log/syslog', 'demo: everything is simulated\n');
    _files['/home/demo/Pictures/wallpaper.png'] = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    _files['/home/demo/Videos/demo.mp4'] = Uint8List(0);
    _files['/home/demo/Downloads/sshlink.apk'] = Uint8List(0);
  }

  final String _home = '/home/demo';

  @override
  Future<String> home() async => _home;

  @override
  Future<List<RemoteEntry>> list(String path) async {
    final entries = _dirs[path];
    if (entries == null) throw FileSystemException('No such directory', path);
    final result = <RemoteEntry>[
      for (final name in entries) _entry(path, name),
    ];
    result.sort((a, b) {
      if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return result;
  }

  RemoteEntry _entry(String dir, String name) {
    final path = _join(dir, name);
    final isDir = _dirs.containsKey(path);
    final bytes = _files[path];
    return RemoteEntry(
      name: name,
      path: path,
      isDirectory: isDir,
      isSymlink: false,
      size: isDir ? 4096 : (bytes?.length ?? 0),
      modifiedAt: DateTime.now().subtract(const Duration(hours: 3)),
      mode: isDir
          ? 'drwxr-xr-x'
          : name.endsWith('.sh')
              ? '-rwxr-xr-x'
              : '-rw-r--r--',
    );
  }

  @override
  Future<void> mkdir(String path) async {
    _ensureParent(path);
    _dirs[path] = <String>[];
  }

  @override
  Future<void> deleteFile(String path) async {
    _files.remove(path);
    _dirs[_parent(path)]?.remove(_name(path));
  }

  @override
  Future<void> deleteDirectory(String path) async {
    _dirs.removeWhere((key, _) => key == path || key.startsWith('$path/'));
    _files.removeWhere((key, _) => key.startsWith('$path/'));
    _dirs[_parent(path)]?.remove(_name(path));
  }

  @override
  Future<void> rename(String from, String to) async {
    final bytes = _files.remove(from);
    if (bytes != null) _files[to] = bytes;
    final children = _dirs.remove(from);
    if (children != null) {
      _dirs[to] = children;
      for (final entry in children) {
        final old = _join(from, entry);
        final next = _join(to, entry);
        if (_dirs.containsKey(old)) {
          final moved = _dirs.remove(old)!;
          _dirs[next] = moved;
        }
        final movedFile = _files.remove(old);
        if (movedFile != null) _files[next] = movedFile;
      }
    }
    _dirs[_parent(from)]?.remove(_name(from));
    _ensureParent(to);
    _dirs[_parent(to)]?.add(_name(to));
  }

  @override
  Future<Uint8List> readBytes(String path, {int maxBytes = 512 * 1024}) async {
    final bytes = _files[path];
    if (bytes == null) throw FileSystemException('No such file', path);
    return bytes.length > maxBytes ? Uint8List.sublistView(bytes, 0, maxBytes) : bytes;
  }

  @override
  Future<String> readText(String path, {int maxBytes = 512 * 1024}) async {
    final bytes = await readBytes(path, maxBytes: maxBytes);
    return utf8.decode(bytes, allowMalformed: true);
  }

  @override
  Future<File> downloadToCache(String remotePath, String name, {void Function(int received)? onProgress}) async {
    final bytes = await readBytes(remotePath, maxBytes: 10 * 1024 * 1024);
    final dir = await getTemporaryDirectory();
    final target = File('${dir.path}/${DateTime.now().millisecondsSinceEpoch}_$name');
    await target.writeAsBytes(bytes, flush: true);
    onProgress?.call(bytes.length);
    return target;
  }

  @override
  Future<void> uploadFile(String localPath, String remotePath, {void Function(int sent)? onProgress}) async {
    final bytes = await File(localPath).readAsBytes();
    _files[remotePath] = bytes;
    _ensureParent(remotePath);
    final parent = _dirs[_parent(remotePath)];
    final name = _name(remotePath);
    if (parent != null && !parent.contains(name)) parent.add(name);
    onProgress?.call(bytes.length);
  }

  @override
  Future<void> createTextFile(String remotePath, String content) async {
    _files[remotePath] = Uint8List.fromList(utf8.encode(content));
    _ensureParent(remotePath);
    final parent = _dirs[_parent(remotePath)];
    final name = _name(remotePath);
    if (parent != null && !parent.contains(name)) parent.add(name);
  }

  @override
  Future<void> close() async {}

  void _ensureParent(String path) {
    final parent = _parent(path);
    _dirs.putIfAbsent(parent, () => <String>[]);
    final name = _name(path);
    final list = _dirs[parent]!;
    if (!list.contains(name)) list.add(name);
  }

  static String _parent(String path) {
    final index = path.lastIndexOf('/');
    return index <= 0 ? '/' : path.substring(0, index);
  }

  static String _name(String path) => path.substring(path.lastIndexOf('/') + 1);

  static String _join(String dir, String name) => dir == '/' ? '/$name' : '$dir/$name';
}
