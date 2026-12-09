import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Official «Альянс Алтын» logo from assets/logo. Never recoloured or stretched.
class AaLogo extends StatelessWidget {
  const AaLogo({this.height = 32, this.onDark, super.key});

  final double height;
  final bool? onDark;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        (onDark ?? Theme.of(context).brightness == Brightness.dark) ? 'assets/logo/logo-color-white.svg' : 'assets/logo/logo-color-black.svg',
        height: height,
        semanticsLabel: 'Альянс Алтын',
      );
}

/// Sign without the wordmark (app icon, compact headers).
class AaSign extends StatelessWidget {
  const AaSign({this.size = 28, super.key});

  final double size;

  @override
  Widget build(BuildContext context) =>
      SvgPicture.asset('assets/logo/favicon-color.svg', width: size, height: size);
}
