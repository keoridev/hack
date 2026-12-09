import 'package:app_base/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Shared building blocks of the worker app.
/// Sized for people 35–45 after a 12-hour shift: large type, 60 dp buttons,
/// one clear action per card.

const double kGap = 16;
const double kRadius = 20;

/// Fixed dark tone for the "pass"-like hero cards in both themes.
const Color kInk = Color(0xFF1B1C20);
const Color kInkLine = Color(0x24FFFFFF);

enum BigButtonKind { primary, secondary, danger, success }

class BigButton extends StatelessWidget {
  const BigButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = BigButtonKind.primary,
    super.key,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final BigButtonKind kind;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, fg, side) = switch (kind) {
      BigButtonKind.primary => (c.accent, Colors.white, BorderSide.none),
      BigButtonKind.success => (c.success, Colors.white, BorderSide.none),
      BigButtonKind.secondary =>
        (c.surface, c.textPrimary, BorderSide(color: c.borderStrong, width: 1.5)),
      BigButtonKind.danger =>
        (c.surface, c.error, BorderSide(color: c.error.withValues(alpha: 0.6), width: 1.5)),
    };
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: c.surfaceElevated,
          disabledForegroundColor: c.textMuted,
          side: side,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 24), const SizedBox(width: 10)],
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({required this.child, this.padding = const EdgeInsets.all(20), this.color, this.borderColor, super.key});

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(kRadius),
        border: Border.all(color: borderColor ?? c.border),
      ),
      child: child,
    );
  }
}

/// Small uppercase caption above a block.
class Caption extends StatelessWidget {
  const Caption(this.text, {this.color, super.key});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
          color: color ?? context.colors.textMuted,
        ),
      );
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 28,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: context.colors.textPrimary,
          ),
        ),
      );
}

/// Icon + label + value row used in info cards.
class InfoRow extends StatelessWidget {
  const InfoRow({required this.icon, required this.label, required this.value, super.key});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 24, color: c.textSecondary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 15, color: c.textMuted)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(fontSize: 18, height: 1.3, fontWeight: FontWeight.w600, color: c.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Coloured notice: tip, warning or success.
class Notice extends StatelessWidget {
  const Notice({required this.icon, required this.text, required this.color, this.title, super.key});

  final IconData icon;
  final String? title;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(title!, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
                  const SizedBox(height: 4),
                ],
                Text(text, style: TextStyle(fontSize: 16, height: 1.4, color: c.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Capacity bar: how full a session is.
class LoadBar extends StatelessWidget {
  const LoadBar({required this.value, required this.full, super.key});

  final double value;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = full ? c.error : value > 0.8 ? c.warning : c.success;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: 8,
        backgroundColor: c.surfaceElevated,
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

/// Bottom sheet with a consistent look: handle, title, content, actions.
Future<T?> showBigSheet<T>(BuildContext context, {required Widget Function(BuildContext) builder}) {
  final c = context.colors;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(color: c.borderStrong, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          builder(ctx),
        ],
      ),
    ),
  );
}
