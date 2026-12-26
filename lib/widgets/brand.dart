import 'package:flutter/material.dart';

import '../theme/perch_theme.dart';

/// The house-and-sun mark used throughout the app.
class PerchMark extends StatelessWidget {
  const PerchMark({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    return Image.asset(
      'assets/branding/mark.png',
      width: size,
      height: size,
      cacheWidth: (size * dpr).round(),
      filterQuality: FilterQuality.high,
      semanticLabel: 'Perch',
    );
  }
}

class PerchWordmark extends StatelessWidget {
  const PerchWordmark({super.key, this.markSize = 30, this.fontSize = 27});

  final double markSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PerchMark(size: markSize),
        const SizedBox(width: 5),
        Text(
          'perch',
          style: TextStyle(
            fontFamily: 'Fraunces',
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            height: 1.0,
            letterSpacing: -0.7,
            color: p.pine,
          ),
        ),
      ],
    );
  }
}
