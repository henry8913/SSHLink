import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// SSHLink brand mark: a terminal prompt inside a soft rounded tile.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 40, this.showWordmark = false, this.wordmarkSize = 20});

  final double size;
  final bool showWordmark;
  final double wordmarkSize;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.primaryText,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.35 : 0.12),
            blurRadius: size * 0.35,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _LogoPainter(
          foreground: c.background,
          accent: c.brand,
          strokeWidth: size * 0.075,
        ),
      ),
    );
    if (!showWordmark) return mark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(width: size * 0.28),
        Text(
          'SSHLink',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: wordmarkSize,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: c.primaryText,
          ),
        ),
      ],
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter({required this.foreground, required this.accent, required this.strokeWidth});

  final Color foreground;
  final Color accent;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = foreground
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(w * 0.29, h * 0.33)
      ..lineTo(w * 0.46, h * 0.5)
      ..lineTo(w * 0.29, h * 0.67);
    canvas.drawPath(path, paint);

    final accentPaint = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.54, h * 0.67), Offset(w * 0.72, h * 0.67), accentPaint);

    final dot = Paint()..color = accent;
    canvas.drawCircle(Offset(w * 0.72, h * 0.33), w * 0.045, dot);
  }

  @override
  bool shouldRepaint(covariant _LogoPainter oldDelegate) =>
      oldDelegate.foreground != foreground || oldDelegate.accent != accent || oldDelegate.strokeWidth != strokeWidth;
}

class AppGlyph extends StatelessWidget {
  const AppGlyph({super.key, this.size = 26});
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CustomPaint(
      size: Size.square(size),
      painter: _ServerGlyphPainter(color: c.primaryText, accent: c.brand),
    );
  }
}

class _ServerGlyphPainter extends CustomPainter {
  _ServerGlyphPainter({required this.color, required this.accent});
  final Color color;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.075
      ..strokeCap = StrokeCap.round;
    final radius = Radius.circular(w * 0.16);
    for (var i = 0; i < 2; i++) {
      final top = w * (0.18 + i * 0.38);
      final rect = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.12, top, w * 0.76, w * 0.26), radius);
      canvas.drawRRect(rect, paint);
      canvas.drawCircle(Offset(w * 0.3, top + w * 0.13), w * 0.025, Paint()..color = accent);
    }
  }

  @override
  bool shouldRepaint(covariant _ServerGlyphPainter oldDelegate) => oldDelegate.color != color || oldDelegate.accent != accent;
}
