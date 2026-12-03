import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

enum AttachSource { camera, photos, files }

/// A phone-style attachment picker: camera, photo library or files.
Future<AttachSource?> showAttachSourceSheet(BuildContext context) {
  return showModalBottomSheet<AttachSource>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) => const _AttachSheet(),
  );
}

class _AttachSheet extends StatelessWidget {
  const _AttachSheet();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  'Attach',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.primaryText,
                  ),
                ),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close_rounded, size: 20, color: c.secondaryText),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _AttachOption(
                    icon: Icons.photo_camera_rounded,
                    label: 'Camera',
                    color: const Color(0xFF5F6368),
                    onTap: () => Navigator.pop(context, AttachSource.camera),
                  ),
                ),
                Expanded(
                  child: _AttachOption(
                    icon: Icons.photo_library_rounded,
                    label: 'Photos',
                    color: const Color(0xFF2F80ED),
                    onTap: () => Navigator.pop(context, AttachSource.photos),
                  ),
                ),
                Expanded(
                  child: _AttachOption(
                    icon: Icons.description_rounded,
                    label: 'Files',
                    color: const Color(0xFF2F6FEB),
                    onTap: () => Navigator.pop(context, AttachSource.files),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachOption extends StatelessWidget {
  const _AttachOption({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 28, color: color),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
