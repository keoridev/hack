import 'package:flutter/animation.dart';

/// Snappy, tactile motion tokens (180-240ms).
abstract final class AppDurations {
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 220);
  static const Duration skeleton = Duration(milliseconds: 1100);

  static const Curve easeOut = Curves.easeOutCubic;
}
