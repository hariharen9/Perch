import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/perch_theme.dart';

/// Displays a home photo from either app storage or a bundled asset.
/// Any missing or unreadable file degrades to a designed placeholder.
class HousePhoto extends StatelessWidget {
  const HousePhoto({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.cacheWidth,
    this.placeholderSeed = 0,
    this.darkPlaceholder = false,
    this.showPlaceholderLabel = false,
    this.semanticLabel,
  });

  final String? path;
  final BoxFit fit;
  final Alignment alignment;
  final int? cacheWidth;
  final int placeholderSeed;
  final bool darkPlaceholder;
  final bool showPlaceholderLabel;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final value = path?.trim() ?? '';
    final placeholder = HousePlaceholder(
      seed: placeholderSeed,
      dark: darkPlaceholder,
      showLabel: showPlaceholderLabel,
    );
    if (value.isEmpty) return placeholder;

    Widget withFade(Widget child, int? frame, bool wasSynchronouslyLoaded) {
      if (wasSynchronouslyLoaded) return child;
      return AnimatedOpacity(
        opacity: frame == null ? 0 : 1,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        child: child,
      );
    }

    Widget onError(BuildContext context, Object error, StackTrace? stackTrace) {
      return placeholder;
    }

    if (value.startsWith('asset:')) {
      return Image.asset(
        value.substring('asset:'.length),
        fit: fit,
        alignment: alignment,
        cacheWidth: cacheWidth,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        semanticLabel: semanticLabel,
        frameBuilder: (context, child, frame, wasSync) =>
            withFade(child, frame, wasSync),
        errorBuilder: onError,
      );
    }

    return Image.file(
      File(value),
      fit: fit,
      alignment: alignment,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      semanticLabel: semanticLabel,
      frameBuilder: (context, child, frame, wasSync) =>
          withFade(child, frame, wasSync),
      errorBuilder: onError,
    );
  }
}

/// A warm, branded fallback for homes that don't have photos yet.
class HousePlaceholder extends StatelessWidget {
  const HousePlaceholder({
    super.key,
    this.seed = 0,
    this.dark = false,
    this.showLabel = false,
  });

  final int seed;
  final bool dark;
  final bool showLabel;

  static const List<List<Color>> _lightPalettes = <List<Color>>[
    <Color>[Color(0xFFDCE9E1), Color(0xFFC2D8CA)],
    <Color>[Color(0xFFF2E5D3), Color(0xFFE4CFB2)],
    <Color>[Color(0xFFE7E3F1), Color(0xFFD2CCE5)],
    <Color>[Color(0xFFF4E1D9), Color(0xFFE8C9BB)],
    <Color>[Color(0xFFDDE8EE), Color(0xFFC2D6E1)],
  ];

  @override
  Widget build(BuildContext context) {
    final palette = dark
        ? const <Color>[Color(0xFF17382C), Color(0xFF2A5E48)]
        : _lightPalettes[seed.abs() % _lightPalettes.length];
    final patternColor = dark
        ? const Color(0xFFFFF9EE).withValues(alpha: 0.085)
        : PerchColors.pine.withValues(alpha: 0.075);
    final iconColor = dark
        ? const Color(0xFFFFF9EE).withValues(alpha: 0.92)
        : PerchColors.pine.withValues(alpha: 0.78);
    final iconBackground = dark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.white.withValues(alpha: 0.55);
    final labelColor = dark
        ? const Color(0xFFFFF9EE).withValues(alpha: 0.86)
        : PerchColors.pine.withValues(alpha: 0.9);

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: palette,
              ),
            ),
          ),
          CustomPaint(painter: _ArchPatternPainter(color: patternColor)),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.cottage_rounded,
                    size: 29,
                    color: iconColor,
                  ),
                ),
                if (showLabel) ...[
                  const SizedBox(height: 10),
                  Text(
                    'No photos yet',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                      color: labelColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Repeating arched-window wallpaper; subtle enough to sit behind content.
class _ArchPatternPainter extends CustomPainter {
  const _ArchPatternPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    const w = 46.0;
    const h = 68.0;
    const stepX = 74.0;
    const stepY = 92.0;

    var row = 0;
    for (double y = -26; y < size.height + 20; y += stepY) {
      final xOffset = row.isEven ? -18.0 : 18.0;
      for (double x = xOffset; x < size.width + stepX; x += stepX) {
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(x, y, w, h),
          topLeft: const Radius.circular(w / 2),
          topRight: const Radius.circular(w / 2),
        );
        canvas.drawRRect(rect, paint);
        canvas.drawLine(
          Offset(x + w / 2, y + h),
          Offset(x + w / 2, y + h + 24),
          paint,
        );
        canvas.drawLine(
          Offset(x - 7, y + h + 24),
          Offset(x + w + 7, y + h + 24),
          paint,
        );
      }
      row++;
    }
  }

  @override
  bool shouldRepaint(covariant _ArchPatternPainter oldDelegate) =>
      oldDelegate.color != color;
}
