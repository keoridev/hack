import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// Official «Альянс Алтын» sun + waves emblem drawn in vector.
class AaLogoMark extends StatelessWidget {
  const AaLogoMark({
    super.key,
    this.size = 34,
    this.monochromeWhite = false,
  });

  final double size;
  final bool monochromeWhite;

  @override
  Widget build(BuildContext context) {
    final color = monochromeWhite ? Colors.white : const Color(0xFFFCB018);
    return CustomPaint(
      size: Size(size * 1.12, size),
      painter: _AaEmblemPainter(color),
    );
  }
}

class _AaEmblemPainter extends CustomPainter {
  _AaEmblemPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final sx = size.width / 64.0;
    final sy = size.height / 56.0;

    // Upper sun dome
    final sun = Path()
      ..moveTo(35 * sx, 4 * sy)
      ..cubicTo(46.5 * sx, 4 * sy, 55.5 * sx, 13 * sy, 55.5 * sx, 24.5 * sy)
      ..cubicTo(55.5 * sx, 26 * sy, 55.3 * sx, 27.5 * sy, 55 * sx, 28.8 * sy)
      ..cubicTo(46 * sx, 28.5 * sy, 39 * sx, 22 * sy, 25.5 * sx, 22 * sy)
      ..cubicTo(21.5 * sx, 22 * sy, 18 * sx, 22.8 * sy, 15 * sx, 24 * sy)
      ..cubicTo(16.5 * sx, 12.5 * sy, 24.8 * sx, 4 * sy, 35 * sx, 4 * sy)
      ..close();
    canvas.drawPath(sun, paint);

    // Wave 1
    final w1 = Path()
      ..moveTo(6 * sx, 27.5 * sy)
      ..cubicTo(15 * sx, 23.5 * sy, 25 * sx, 23.5 * sy, 34.5 * sx, 27.8 * sy)
      ..cubicTo(42.5 * sx, 31.4 * sy, 48.5 * sx, 32.2 * sy, 54.5 * sx, 31.2 * sy)
      ..cubicTo(53.2 * sx, 34.8 * sy, 50.8 * sx, 37.8 * sy, 48 * sx, 40 * sy)
      ..cubicTo(41 * sx, 40.5 * sy, 34.5 * sx, 38 * sy, 27.5 * sx, 35.2 * sy)
      ..cubicTo(20.5 * sx, 32.4 * sy, 14 * sx, 31.5 * sy, 9.5 * sx, 32.5 * sy)
      ..close();
    canvas.drawPath(w1, paint);

    // Wave 2
    final w2 = Path()
      ..moveTo(13 * sx, 37 * sy)
      ..cubicTo(20 * sx, 35 * sy, 27 * sx, 36.8 * sy, 34 * sx, 39.8 * sy)
      ..cubicTo(39.5 * sx, 42.2 * sy, 44.2 * sx, 43 * sy, 48.2 * sx, 42.5 * sy)
      ..cubicTo(45.2 * sx, 45.8 * sy, 41.2 * sx, 48.2 * sy, 36.8 * sx, 49.5 * sy)
      ..cubicTo(31.5 * sx, 48.5 * sy, 26 * sx, 45.5 * sy, 18.5 * sx, 43.5 * sy)
      ..close();
    canvas.drawPath(w2, paint);

    // Wave 3
    final w3 = Path()
      ..moveTo(21 * sx, 47 * sy)
      ..cubicTo(26.5 * sx, 46.5 * sy, 31.5 * sx, 48.8 * sy, 35.5 * sx, 50.8 * sy)
      ..cubicTo(31.8 * sx, 52.8 * sy, 28.5 * sx, 54 * sy, 26.5 * sx, 54.8 * sy)
      ..close();
    canvas.drawPath(w3, paint);
  }

  @override
  bool shouldRepaint(covariant _AaEmblemPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Brandbook modular grid divider: `+ СЕКТОР 01-1 ──────── + ПИОНЕРСКИЙ`
class AaSectorHeader extends StatelessWidget {
  const AaSectorHeader({
    required this.leftLabel,
    required this.rightLabel,
    super.key,
  });

  final String leftLabel;
  final String rightLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Text(
          '+',
          style: TextStyle(
            color: colors.accent,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            leftLabel.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 1,
            color: colors.accent.withValues(alpha: 0.3),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            rightLabel.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: colors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '+',
          style: TextStyle(
            color: colors.accent,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ],
    );
  }
}

/// Signature «Альянс Алтын» gradient digital card (Brandbook p. 45).
class AaGradientCard extends StatelessWidget {
  const AaGradientCard({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.gradient = AppColors.activeCardGradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppRadii.card),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF760D).withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

enum AaStatusType { norm, alarm, warn }

/// Semantic status pill using brandbook colors (#00948D Norm, #E22D00 Alarm).
class AaStatusBadge extends StatelessWidget {
  const AaStatusBadge({
    required this.label,
    required this.type,
    super.key,
    this.icon,
  });

  final String label;
  final AaStatusType type;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (type) {
      AaStatusType.norm => (const Color(0xFF00948D), const Color(0x1F00948D)),
      AaStatusType.alarm => (const Color(0xFFE22D00), const Color(0x1FE22D00)),
      AaStatusType.warn => (const Color(0xFFFF760D), const Color(0x1FFF760D)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.full),
        border: Border.all(color: fg.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
