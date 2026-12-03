import 'dart:convert';
import 'dart:typed_data';

import 'tmux_session_info.dart';

/// The simulated Linux box behind the demo sandbox.
///
/// A single instance is shared by every demo window and by the demo SFTP
/// screen, so opening a second window, uploading a file or deleting a folder
/// behaves like doing it on one real machine. Everything lives in memory and is
/// discarded when the app process ends.
class DemoMachine {
  DemoMachine._() {
    _seed();
  }

  static final DemoMachine instance = DemoMachine._();

  final Map<String, List<String>> dirs = <String, List<String>>{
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
    '/home/demo/GitHub/sshlink/lib': [
      'main.dart',
      'terminal.dart',
      'store.dart',
    ],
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

  final Map<String, Uint8List> files = <String, Uint8List>{};

  final List<TmuxSessionInfo> tmuxSessions = <TmuxSessionInfo>[
    TmuxSessionInfo(
      name: 'sshlink',
      windows: 2,
      attached: true,
      created: 1764700000,
    ),
    TmuxSessionInfo(
      name: 'deploy',
      windows: 1,
      attached: false,
      created: 1764703600,
    ),
  ];

  /// Demo windows where the user explicitly enabled simulated persistence.
  final Set<String> persistentWindows = <String>{};

  void _seed() {
    void text(String path, String content) {
      files[path] = Uint8List.fromList(utf8.encode(content));
    }

    text(
      '/home/demo/README.md',
      '# SSHLink\n\nA fast, private SSH client for iPhone, Android, macOS,\nWindows and Linux. No account, no cloud: your vault stays on\nthe device.\n\nThis is the demo sandbox. Open the Hosts tab to add a real server.',
    );
    text(
      '/home/demo/notes.txt',
      'Remember: rotate the homelab deploy key next Friday.\nThe staging box lives behind the jump host.\nTry the AI bar above the keyboard and the command suggestions.',
    );
    text(
      '/home/demo/deploy.sh',
      '#!/usr/bin/env bash\nset -euo pipefail\necho "Deploying SSHLink demo..."\nsleep 1\necho "Done."\n',
    );
    text(
      '/home/demo/Desktop/welcome.txt',
      'Welcome to the SSHLink demo.\nTry neofetch, ls -la, cd, cat, top and the AI bar.\nEverything here is simulated and local.\n',
    );
    text(
      '/home/demo/Documents/budget.md',
      '# Homelab budget\n\n- VPS ................ 5 EUR/month\n- Domain ............. 12 EUR/year\n- Coffee ............. too much\n',
    );
    text(
      '/home/demo/Documents/todo.txt',
      '- Test the tmux manager\n- Try a custom theme\n- Import the ssh config\n- Enable Face ID\n',
    );
    text(
      '/home/demo/Public/share.txt',
      'A shared note from the demo filesystem.\nNothing leaves the device.\n',
    );
    text('/home/demo/Music/playlist.m3u', '#EXTM3U\nfocus.mp3\nrain.mp3\n');
    text('/home/demo/Templates/empty.txt', '');
    text(
      '/home/demo/GitHub/sshlink/README.md',
      '# SSHLink\n\nFlutter SSH client with local vault, SFTP, tunnels,\ntmux persistence, themes, fonts and AI commands.\n',
    );
    text(
      '/home/demo/GitHub/sshlink/pubspec.yaml',
      'name: sshlink\ndescription: A fast, private SSH client.\nversion: 1.0.0+1\n',
    );
    text(
      '/home/demo/GitHub/sshlink/lib/main.dart',
      'void main() {\n  runApp(const SshLinkApp());\n}\n',
    );
    text(
      '/home/demo/GitHub/sshlink/lib/terminal.dart',
      '// Terminal session for the demo.\n',
    );
    text(
      '/home/demo/GitHub/sshlink/lib/store.dart',
      '// Encrypted local store.\n',
    );
    text(
      '/home/demo/GitHub/api/server.py',
      'from http.server import HTTPServer, SimpleHTTPRequestHandler\n\nHTTPServer(("0.0.0.0", 8080), SimpleHTTPRequestHandler).serve_forever()\n',
    );
    text(
      '/home/demo/GitHub/api/requirements.txt',
      'fastapi==0.115.0\nuvicorn==0.32.0\n',
    );
    text(
      '/etc/os-release',
      'PRETTY_NAME="SSHLink Demo Linux 1.0"\nNAME="SSHLink Demo"\nVERSION_ID="1.0"\nID=sshlink\nHOME_URL="https://github.com/henry8913/SSHLink"\n',
    );
    text('/etc/hostname', 'sshlink-demo\n');
    text('/tmp/sshlink-demo.log', 'demo sandbox started\n');
    text('/var/log/syslog', 'demo: everything is simulated\n');
    files['/home/demo/Pictures/wallpaper.png'] = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    files['/home/demo/Videos/demo.mp4'] = Uint8List(0);
    files['/home/demo/Downloads/sshlink.apk'] = Uint8List(0);
  }

  String? readText(String path) {
    final bytes = files[path];
    if (bytes == null) return null;
    return utf8.decode(bytes, allowMalformed: true);
  }

  Uint8List? readBytes(String path) => files[path];

  int sizeOf(String path) =>
      files[path]?.length ?? (dirs.containsKey(path) ? 4096 : 0);

  bool isDir(String path) => dirs.containsKey(path);

  void writeText(String path, String content) {
    files[path] = Uint8List.fromList(utf8.encode(content));
    _register(path);
  }

  void writeBytes(String path, Uint8List bytes) {
    files[path] = bytes;
    _register(path);
  }

  void mkdir(String path) {
    dirs[path] = <String>[];
    _register(path);
  }

  void remove(String path) {
    dirs.removeWhere((key, _) => key == path || key.startsWith('$path/'));
    files.removeWhere((key, _) => key == path || key.startsWith('$path/'));
    final parent = parentOf(path);
    dirs[parent]?.remove(nameOf(path));
  }

  void rename(String from, String to) {
    final bytes = files.remove(from);
    if (bytes != null) files[to] = bytes;
    final children = dirs.remove(from);
    if (children != null) {
      dirs[to] = children;
      for (final entry in children) {
        final oldPath = join(from, entry);
        final newPath = join(to, entry);
        final childBytes = files.remove(oldPath);
        if (childBytes != null) files[newPath] = childBytes;
        final grandChildren = dirs.remove(oldPath);
        if (grandChildren != null) dirs[newPath] = grandChildren;
      }
    }
    dirs[parentOf(from)]?.remove(nameOf(from));
    _register(to);
  }

  void ensureTmux(String shell) {
    if (tmuxSessions.any((session) => session.name == shell)) return;
    tmuxSessions.add(
      TmuxSessionInfo(
        name: shell,
        windows: 1,
        attached: true,
        created: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      ),
    );
  }

  void _register(String path) {
    final parent = parentOf(path);
    final list = dirs.putIfAbsent(parent, () => <String>[]);
    final name = nameOf(path);
    if (!list.contains(name)) list.add(name);
  }

  static String parentOf(String path) {
    final index = path.lastIndexOf('/');
    return index <= 0 ? '/' : path.substring(0, index);
  }

  static String nameOf(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  static String join(String dir, String name) =>
      dir == '/' ? '/$name' : '$dir/$name';
}
