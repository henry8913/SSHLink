import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'demo_machine.dart';
import 'remote_file_system.dart';

/// Remote filesystem surface over the shared [DemoMachine]. It is used by the
/// SFTP screen and by attachment previews, so the files you upload in the demo
/// are the same ones the simulated shell can `ls` and `cat`.
class DemoFileSystem implements RemoteFileSystem {
  DemoMachine get _machine => DemoMachine.instance;

  @override
  Future<String> home() async => '/home/demo';

  @override
  Future<List<RemoteEntry>> list(String path) async {
    final entries = _machine.dirs[path];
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
    final path = DemoMachine.join(dir, name);
    final isDir = _machine.isDir(path);
    final bytes = _machine.readBytes(path);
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
  Future<void> mkdir(String path) async => _machine.mkdir(path);

  @override
  Future<void> deleteFile(String path) async => _machine.remove(path);

  @override
  Future<void> deleteDirectory(String path) async => _machine.remove(path);

  @override
  Future<void> rename(String from, String to) async => _machine.rename(from, to);

  @override
  Future<Uint8List> readBytes(String path, {int maxBytes = 512 * 1024}) async {
    final bytes = _machine.readBytes(path);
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
    _machine.writeBytes(remotePath, bytes);
    onProgress?.call(bytes.length);
  }

  @override
  Future<void> createTextFile(String remotePath, String content) async {
    _machine.writeText(remotePath, content);
  }

  @override
  Future<void> close() async {}
}
