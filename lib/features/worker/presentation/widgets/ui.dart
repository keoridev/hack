import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

const double kGap = 16;
const double kRadius = AA.rCard;
const Color kInk = Color(0xFF000000);
const Color kInkLine = Color(0x29FFFFFF);

enum BigButtonKind { primary, secondary, dark, danger, success }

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
      BigButtonKind.primary => (AA.yellow, AA.ink, BorderSide.none),
      BigButtonKind.dark => (AA.inverted, Colors.white, BorderSide.none),
      BigButtonKind.success => (c.success, Colors.white, BorderSide.none),
      BigButtonKind.secondary => (
        Colors.transparent,
        c.textPrimary,
        BorderSide(color: c.borderStrong, width: 1.2),
      ),
      BigButtonKind.danger => (
        Colors.transparent,
        c.error,
        BorderSide(color: c.error, width: 1.2),
      ),
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: double.infinity,
        minHeight: AA.control + 4,
      ),
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: AA.disabled,
          disabledForegroundColor: Colors.white,
          overlayColor: kind == BigButtonKind.primary ? AA.yellowPressed : null,
          side: side,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AA.rButton),
          ),
          textStyle: const TextStyle(
            fontFamily: AA.font,
            fontSize: 17,
            fontWeight: FontWeight.w500,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 22),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(label, maxLines: 3, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.borderColor,
    super.key,
  });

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
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 1.2),
      ),
      child: child,
    );
  }
}

class Caption extends StatelessWidget {
  const Caption(this.text, {this.color, super.key});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: AA.label(color ?? AA.orange).copyWith(fontSize: 13),
      );
}

class CrossRule extends StatelessWidget {
  const CrossRule(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final line = context.colors.border;
    return Row(
      children: [
        Flexible(child: Caption(text)),
        const SizedBox(width: 12),
        Expanded(child: Container(height: 1, color: line)),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: CrossMark(size: 12),
        ),
        SizedBox(width: 24, child: Container(height: 1, color: line)),
      ],
    );
  }
}

class CrossMark extends StatelessWidget {
  const CrossMark({this.size = 12, this.color, super.key});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.textMuted;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(width: size, height: 1.6, color: c),
          Container(width: 1.6, height: size, color: c),
        ],
      ),
    );
  }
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
            fontSize: 32,
            height: 1.1,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.3,
            color: context.colors.textPrimary,
          ),
        ),
      );
}

class InfoRow extends StatelessWidget {
  const InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    super.key,
  });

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
              borderRadius: BorderRadius.circular(AA.rButton),
            ),
            child: Icon(icon, size: 22, color: c.textPrimary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 15, color: c.textMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                    color: c.textPrimary,
                    fontFeatures: AA.tnum,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Notice extends StatelessWidget {
  const Notice({
    required this.icon,
    required this.text,
    required this.color,
    this.title,
    super.key,
  });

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
        color: c.background,
        borderRadius: BorderRadius.circular(AA.rInput),
        border: Border.all(color: color, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.4,
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LoadBar extends StatelessWidget {
  const LoadBar({required this.value, required this.full, super.key});

  final double value;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = full ? c.error : c.success;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: 6,
        backgroundColor: c.border,
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

Future<T?> showBigSheet<T>(
  BuildContext context, {
  required Widget Function(BuildContext) builder,
}) {
  final c = context.colors;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AA.rCard)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 + MediaQuery.viewInsetsOf(ctx).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: c.borderStrong,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          builder(ctx),
        ],
      ),
    ),
  );
}
