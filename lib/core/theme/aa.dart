import 'package:flutter/material.dart';

/// «Альянс Алтын» corporate tokens (AltynAlyans-design-mobile/tokens.json).
abstract final class AA {
  static const yellow = Color(0xFFFCB018);
  static const yellowPressed = Color(0xFFF08811);
  static const yellowSoft = Color(0xFFFFECC5);
  static const orange = Color(0xFFFF760D);
  static const ink = Color(0xFF121212); // text on yellow buttons
  static const black = Color(0xFF000000);
  static const inverted = Color(0xFF262626);
  static const darkGray = Color(0xFF333333);
  static const gray = Color(0xFF646464);
  static const lightGray = Color(0xFFA7A7A7);
  static const gray100 = Color(0xFFF4F4F4);
  static const gray200 = Color(0xFFEAEAEA);
  static const gray300 = Color(0xFFD9D9D9);
  static const disabled = Color(0xFFD3D3D3);
  static const norma = Color(0xFF00948D);
  static const avariya = Color(0xFFE22D00);

  static const font = 'Onest';

  static const control = 52.0;
  static const rButton = 12.0;
  static const rInput = 16.0;
  static const rCard = 24.0;

  static const tnum = [FontFeature.tabularFigures()];

  /// Section label: caps, 12–13, weight 500.
  static TextStyle label([Color color = orange]) =>
      TextStyle(fontSize: 12, height: 1, fontWeight: FontWeight.w500, letterSpacing: 0.6, color: color);

  /// Numbers: tabular, so columns do not jump.
  static TextStyle number(double size, {Color? color, FontWeight weight = FontWeight.w500}) => TextStyle(
        fontSize: size,
        height: 1.0,
        fontWeight: weight,
        letterSpacing: -0.02 * size,
        color: color,
        fontFeatures: tnum,
      );
}
