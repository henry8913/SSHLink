import 'dart:io';
import 'dart:typed_data';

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

/// Common surface used by the SFTP screen. Real hosts use [SftpService];
/// the demo sandbox uses [DemoFileSystem] over an in-memory Linux tree.
abstract class RemoteFileSystem {
  Future<String> home();
  Future<List<RemoteEntry>> list(String path);
  Future<void> mkdir(String path);
  Future<void> deleteFile(String path);
  Future<void> deleteDirectory(String path);
  Future<void> rename(String from, String to);
  Future<Uint8List> readBytes(String path, {int maxBytes = 512 * 1024});
  Future<String> readText(String path, {int maxBytes = 512 * 1024});
  Future<File> downloadToCache(String remotePath, String name, {void Function(int received)? onProgress});
  Future<void> uploadFile(String localPath, String remotePath, {void Function(int sent)? onProgress});
  Future<void> createTextFile(String remotePath, String content);
  Future<void> close();
}
