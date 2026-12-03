import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../ssh/session_manager.dart';
import '../../ssh/sftp_service.dart';
import '../../ssh/terminal_session.dart';

class SftpScreen extends StatefulWidget {
  const SftpScreen({super.key, required this.session});
  final TerminalSession session;

  @override
  State<SftpScreen> createState() => _SftpScreenState();
}

class _SftpScreenState extends State<SftpScreen> {
  RemoteFileSystem? _sftp;
  String? _path;
  List<RemoteEntry> _entries = const [];
  bool _loading = true;
  String? _error;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final sftp = await widget.session.openSftp();
      final home = await sftp.home();
      if (!mounted) return;
      setState(() => _sftp = sftp);
      await _load(home);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _load(String path) async {
    final sftp = _sftp;
    if (sftp == null) return;
    setState(() {
      _loading = true;
      _error = null;
      _path = path;
    });
    try {
      final entries = await sftp.list(path);
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  String get _currentPath => _path ?? '/';

  void _goUp() {
    if (_currentPath == '/') return;
    final parts = _currentPath.split('/').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return;
    parts.removeLast();
    _load('/${parts.join('/')}');
  }

  Future<void> _refresh() => _load(_currentPath);

  Future<void> _createFolder() async {
    final name = await showInputDialog(context, title: 'New folder', hint: 'folder-name', confirmLabel: 'Create');
    if (name == null || name.trim().isEmpty) return;
    final path = _join(_currentPath, name.trim());
    try {
      await _sftp!.mkdir(path);
      await _refresh();
      if (mounted) showToast(context, 'Folder created', icon: Icons.check_rounded);
    } catch (error) {
      if (mounted) showToast(context, 'Could not create folder: $error', icon: Icons.error_outline_rounded, error: true);
    }
  }

  Future<void> _upload() async {
    final sftp = _sftp;
    if (sftp == null) return;
    final files = await FilePicker.pickFiles();
    if (files.isEmpty) return;
    var uploaded = 0;
    for (final file in files) {
      try {
        var localPath = file.path;
        if (localPath == null) {
          final tempDir = await getTemporaryDirectory();
          final temp = File('${tempDir.path}/${file.name}');
          await temp.writeAsBytes(await file.readAsBytes(), flush: true);
          localPath = temp.path;
        }
        final remotePath = _join(_currentPath, file.name);
        await sftp.uploadFile(localPath, remotePath);
        uploaded++;
      } catch (error) {
        if (mounted) showToast(context, 'Upload failed: $error', icon: Icons.error_outline_rounded, error: true);
      }
    }
    await _refresh();
    if (mounted && uploaded > 0) {
      showToast(context, uploaded == 1 ? 'File uploaded' : '$uploaded files uploaded', icon: Icons.upload_file_rounded);
    }
  }

  Future<void> _download(RemoteEntry entry) async {
    File? temp;
    try {
      temp = await _sftp!.downloadToCache(entry.path, entry.name);
      final uri = await FilePicker.saveFile(
        dialogTitle: 'Save ${entry.name}',
        fileName: entry.name,
        bytes: await temp.readAsBytes(),
        mimeType: 'application/octet-stream',
      );
      if (!mounted) return;
      showToast(
        context,
        uri == null ? 'Download cancelled' : 'Saved ${entry.name}',
        icon: uri == null ? Icons.info_outline_rounded : Icons.download_done_rounded,
      );
    } catch (error) {
      if (mounted) showToast(context, 'Download failed: $error', icon: Icons.error_outline_rounded, error: true);
    } finally {
      try {
        await temp?.delete();
      } catch (_) {}
    }
  }

  Future<void> _preview(RemoteEntry entry) async {
    if (entry.size > 2 * 1024 * 1024) {
      await _fileActions(entry);
      return;
    }
    try {
      final bytes = await _sftp!.readBytes(entry.path, maxBytes: 512 * 1024);
      if (!mounted) return;
      await showAppSheet<void>(
        context,
        expand: true,
        builder: (sheetContext) {
          final c = sheetContext.colors;
          final ext = _extension(entry.name);
          final isImage = const ['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp'].contains(ext);
          return Column(
            children: [
              SheetHeader(
                title: entry.name,
                subtitle: '${entry.sizeLabel} · ${entry.mode}',
                onClose: () => Navigator.pop(sheetContext),
                trailing: IconButton(
                  icon: const Icon(Icons.download_rounded),
                  tooltip: 'Download',
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _download(entry);
                  },
                ),
              ),
              Expanded(
                child: isImage
                    ? InteractiveViewer(
                        maxScale: 4,
                        child: Center(child: Image.memory(Uint8List.fromList(bytes), errorBuilder: (_, _, _) => const _PreviewError())),
                      )
                    : SingleChildScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.all(16),
                        child: SelectableText(
                          _safeText(bytes),
                          style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11.5, height: 1.55, color: c.primaryText),
                        ),
                      ),
              ),
            ],
          );
        },
      );
    } catch (error) {
      await _fileActions(entry, error: error.toString());
    }
  }

  Future<void> _fileActions(RemoteEntry entry, {String? error}) async {
    await showActionSheet(
      context,
      title: entry.name,
      subtitle: error ?? '${entry.sizeLabel} · ${entry.mode}',
      actions: [
        if (error == null)
          ActionSheetItem(
            label: 'Preview',
          keepOpen: true,
            icon: Icons.visibility_outlined,
            onTap: () => _preview(entry),
          ),
        ActionSheetItem(
          label: 'Download',
          keepOpen: true,
          icon: Icons.download_rounded,
          onTap: () => _download(entry),
        ),
        ActionSheetItem(
          label: 'Copy path',
          icon: Icons.link_rounded,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: entry.path));
            if (mounted) showToast(context, 'Remote path copied');
          },
        ),
        ActionSheetItem(
          label: 'Rename',
          keepOpen: true,
          icon: Icons.drive_file_rename_outline_rounded,
          onTap: () async {
            final name = await showInputDialog(context, title: 'Rename', initialValue: entry.name, confirmLabel: 'Rename');
            if (name == null || name.trim().isEmpty) return;
            try {
              await _sftp!.rename(entry.path, _join(_currentPath, name.trim()));
              await _refresh();
            } catch (e) {
              if (mounted) showToast(context, 'Rename failed: $e', icon: Icons.error_outline_rounded, error: true);
            }
          },
        ),
        ActionSheetItem(
          label: 'Delete',
          keepOpen: true,
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await showConfirmDialog(
              context,
              title: 'Delete ${entry.name}?',
              message: 'This removes the ${entry.isDirectory ? 'folder' : 'file'} from the server. This cannot be undone.',
              confirmLabel: 'Delete',
              destructive: true,
            );
            if (!confirmed) return;
            try {
              if (entry.isDirectory) {
                await _sftp!.deleteDirectory(entry.path);
              } else {
                await _sftp!.deleteFile(entry.path);
              }
              await _refresh();
            } catch (e) {
              if (mounted) showToast(context, 'Delete failed: $e', icon: Icons.error_outline_rounded, error: true);
            }
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final manager = context.watch<SessionManager>();
    if (!manager.sessions.any((s) => s.id == widget.session.id)) {
      return Scaffold(body: Center(child: Text('Session closed', style: TextStyle(color: c.secondaryText))));
    }
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppTopBar(
              title: 'Files',
              subtitle: widget.session.host.displayName,
              leading: const BackButtonCircle(),
              actions: [
                CircleIconButton(icon: Icons.create_new_folder_outlined, size: 40, tooltip: 'New folder', onPressed: _createFolder),
                const SizedBox(width: 8),
                CircleIconButton(icon: Icons.upload_file_rounded, size: 40, tooltip: 'Upload', onPressed: _upload),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _currentPath == '/' ? null : _goUp,
                    icon: const Icon(Icons.arrow_upward_rounded, size: 19),
                    tooltip: 'Parent folder',
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        reverse: true,
                        children: _breadcrumbs(context),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _loading ? null : _refresh,
                    icon: const Icon(Icons.refresh_rounded, size: 19),
                    tooltip: 'Refresh',
                  ),
                ],
              ),
            ),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
            else if (_error != null)
              Expanded(
                child: EmptyState(
                  icon: Icons.folder_off_outlined,
                  title: 'Could not read this folder',
                  description: _error!,
                  action: SizedBox(
                    width: 220,
                    child: PrimaryButton(label: 'Try again', onPressed: _refresh),
                  ),
                ),
              )
            else
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  color: c.primaryText,
                  child: ResponsivePage(
                    maxWidth: 860,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    child: _entries.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 60),
                              EmptyState(
                                icon: Icons.folder_open_rounded,
                                title: 'Empty folder',
                                description: 'Upload a file or create a folder to get started.',
                                compact: true,
                              ),
                            ],
                          )
                        : ListView.separated(
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: _entries.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 6),
                            itemBuilder: (context, index) {
                              final entry = _entries[index];
                              return _FileRow(
                                entry: entry,
                                onTap: () => entry.isDirectory ? _load(entry.path) : _preview(entry),
                                onMore: () => _fileActions(entry),
                              );
                            },
                          ),
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
              child: Row(
                children: [
                  Icon(Icons.cloud_done_outlined, size: 13, color: c.tertiaryText),
                  const SizedBox(width: 5),
                  Text(
                    'SFTP · ${_entries.length} items',
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: c.tertiaryText),
                  ),
                  const Spacer(),
                  Text(
                    widget.session.host.address,
                    style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 9.5, color: c.tertiaryText),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _breadcrumbs(BuildContext context) {
    final c = context.colors;
    final parts = _currentPath.split('/').where((p) => p.isNotEmpty).toList();
    final widgets = <Widget>[
      TextButton(
        onPressed: () => _load('/'),
        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 30)),
        child: Icon(Icons.home_rounded, size: 16, color: c.secondaryText),
      ),
    ];
    var accumulated = '';
    for (final part in parts) {
      accumulated += '/$part';
      final target = accumulated;
      widgets.add(
        TextButton(
          onPressed: () => _load(target),
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: const Size(0, 30)),
          child: Text(
            part,
            style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11.5, color: c.primaryText),
          ),
        ),
      );
      widgets.add(Icon(Icons.chevron_right_rounded, size: 14, color: c.tertiaryText));
    }
    return widgets;
  }

  static String _join(String base, String name) {
    if (base == '/') return '/$name';
    return '$base/$name';
  }

  static String _extension(String name) {
    final index = name.lastIndexOf('.');
    if (index == -1) return '';
    return name.substring(index + 1).toLowerCase();
  }

  static String _safeText(List<int> bytes) {
    final text = String.fromCharCodes(bytes);
    return text.replaceAll('\x00', '');
  }
}

class _PreviewError extends StatelessWidget {
  const _PreviewError();

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.broken_image_outlined,
      title: 'Preview unavailable',
      description: 'This file could not be rendered. You can still download it.',
      compact: true,
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.entry, required this.onTap, required this.onMore});
  final RemoteEntry entry;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final icon = _iconFor(entry);
    final tint = _tintFor(entry, c);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      radius: 16,
      shadow: false,
      border: true,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 19, color: tint),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      entry.isDirectory ? 'Folder' : entry.sizeLabel,
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: c.secondaryText),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      entry.mode,
                      style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 9, color: c.tertiaryText),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onMore,
            icon: Icon(Icons.more_horiz_rounded, size: 19, color: c.tertiaryText),
            tooltip: 'File actions',
          ),
        ],
      ),
    );
  }

  static IconData _iconFor(RemoteEntry entry) {
    if (entry.isDirectory) return Icons.folder_rounded;
    if (entry.isSymlink) return Icons.link_rounded;
    final ext = entry.name.contains('.') ? entry.name.split('.').last.toLowerCase() : '';
    return switch (ext) {
      'png' || 'jpg' || 'jpeg' || 'gif' || 'webp' || 'svg' => Icons.image_outlined,
      'zip' || 'tar' || 'gz' || 'tgz' || 'rar' || '7z' => Icons.archive_outlined,
      'sh' || 'bash' || 'zsh' || 'py' || 'js' || 'ts' || 'dart' || 'go' || 'rs' || 'rb' || 'php' || 'yml' || 'yaml' || 'json' || 'toml' => Icons.code_rounded,
      'pdf' => Icons.picture_as_pdf_outlined,
      'mp4' || 'mov' || 'mkv' || 'webm' || 'mp3' || 'wav' || 'flac' => Icons.play_circle_outline_rounded,
      'log' || 'txt' || 'md' || 'conf' || 'ini' => Icons.description_outlined,
      _ => Icons.insert_drive_file_outlined,
    };
  }

  static Color _tintFor(RemoteEntry entry, AppColors c) {
    if (entry.isDirectory) return const Color(0xFF8A5A12);
    final ext = entry.name.contains('.') ? entry.name.split('.').last.toLowerCase() : '';
    if (const ['png', 'jpg', 'jpeg', 'gif', 'webp'].contains(ext)) return const Color(0xFF167C80);
    if (const ['sh', 'py', 'js', 'ts', 'dart', 'go', 'rs', 'yml', 'json'].contains(ext)) return const Color(0xFF2B59FF);
    if (const ['zip', 'tar', 'gz', 'rar'].contains(ext)) return const Color(0xFF8E3FA8);
    return c.secondaryText;
  }
}
