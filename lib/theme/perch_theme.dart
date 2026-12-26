import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Perch's light palette: warm paper, deep pine, and a touch of terracotta.
abstract final class PerchColors {
  static const Color pine = Color(0xFF214D3C);
  static const Color pineDeep = Color(0xFF17382C);
  static const Color pineSoft = Color(0xFFE5EFE8);
  static const Color pineMist = Color(0xFFF0F6F2);
  static const Color cream = Color(0xFFF7F3EC);
  static const Color creamDeep = Color(0xFFF0EAE0);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF1D2822);
  static const Color muted = Color(0xFF6C746D);
  static const Color faint = Color(0xFF9AA19A);
  static const Color line = Color(0xFFE8E2D8);
  static const Color lineStrong = Color(0xFFD9D1C4);
  static const Color terracotta = Color(0xFFD9784F);
  static const Color terracottaDeep = Color(0xFFB4552D);
  static const Color terracottaSoft = Color(0xFFFBE8DE);
  static const Color danger = Color(0xFFB3402F);
  static const Color dangerSoft = Color(0xFFFBE7E2);
  static const Color amberSoft = Color(0xFFFBF0D8);
}

/// Theme-aware semantic colors exposed via `context.palette`.
/// Light mode matches [PerchColors] exactly; dark mode shifts to a warm
/// forest-night editorial palette instead of harsh pure black.
@immutable
class PerchPalette extends ThemeExtension<PerchPalette> {
  const PerchPalette({
    required this.isDark,
    required this.pine,
    required this.pineDeep,
    required this.pineSoft,
    required this.pineMist,
    required this.primaryFill,
    required this.primaryText,
    required this.cream,
    required this.creamDeep,
    required this.surface,
    required this.surfaceElevated,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.line,
    required this.lineStrong,
    required this.terracotta,
    required this.terracottaDeep,
    required this.terracottaSoft,
    required this.danger,
    required this.dangerSoft,
    required this.whatsappFg,
    required this.whatsappBg,
    required this.overlaySurface,
    required this.cardShadow,
  });

  final bool isDark;
  final Color pine;
  final Color pineDeep;
  final Color pineSoft;
  final Color pineMist;
  final Color primaryFill;
  final Color primaryText;
  final Color cream;
  final Color creamDeep;
  final Color surface;
  final Color surfaceElevated;
  final Color ink;
  final Color muted;
  final Color faint;
  final Color line;
  final Color lineStrong;
  final Color terracotta;
  final Color terracottaDeep;
  final Color terracottaSoft;
  final Color danger;
  final Color dangerSoft;
  final Color whatsappFg;
  final Color whatsappBg;
  final Color overlaySurface;
  final List<BoxShadow> cardShadow;

  SystemUiOverlayStyle get systemBars =>
      isDark ? kLightSystemBars : kDarkSystemBars;

  static const PerchPalette light = PerchPalette(
    isDark: false,
    pine: PerchColors.pine,
    pineDeep: PerchColors.pineDeep,
    pineSoft: PerchColors.pineSoft,
    pineMist: PerchColors.pineMist,
    primaryFill: PerchColors.pine,
    primaryText: Color(0xFFFFFBF4),
    cream: PerchColors.cream,
    creamDeep: PerchColors.creamDeep,
    surface: PerchColors.surface,
    surfaceElevated: Color(0xFFFFFFFF),
    ink: PerchColors.ink,
    muted: PerchColors.muted,
    faint: PerchColors.faint,
    line: PerchColors.line,
    lineStrong: PerchColors.lineStrong,
    terracotta: PerchColors.terracotta,
    terracottaDeep: PerchColors.terracottaDeep,
    terracottaSoft: PerchColors.terracottaSoft,
    danger: PerchColors.danger,
    dangerSoft: PerchColors.dangerSoft,
    whatsappFg: Color(0xFF1F7A4D),
    whatsappBg: Color(0xFFE5F4EC),
    overlaySurface: Color(0xF2FFFDF9),
    cardShadow: kSoftShadow,
  );

  static const PerchPalette dark = PerchPalette(
    isDark: true,
    pine: Color(0xFF66C798),
    pineDeep: Color(0xFF42A174),
    pineSoft: Color(0xFF1C3529),
    pineMist: Color(0xFF14271E),
    primaryFill: Color(0xFF28684E),
    primaryText: Color(0xFFFFFBF4),
    cream: Color(0xFF0F1613),
    creamDeep: Color(0xFF16201B),
    surface: Color(0xFF18231E),
    surfaceElevated: Color(0xFF1E2C25),
    ink: Color(0xFFF2EDE4),
    muted: Color(0xFFA6B0A8),
    faint: Color(0xFF727E75),
    line: Color(0xFF26352E),
    lineStrong: Color(0xFF34473E),
    terracotta: Color(0xFFE7926A),
    terracottaDeep: Color(0xFFF2A984),
    terracottaSoft: Color(0xFF3A241A),
    danger: Color(0xFFEE7B6C),
    dangerSoft: Color(0xFF3B1F1B),
    whatsappFg: Color(0xFF6BD8A2),
    whatsappBg: Color(0xFF173527),
    overlaySurface: Color(0xE816201B),
    cardShadow: <BoxShadow>[
      BoxShadow(color: Color(0x55050806), blurRadius: 24, offset: Offset(0, 10)),
      BoxShadow(color: Color(0x33050806), blurRadius: 4, offset: Offset(0, 2)),
    ],
  );

  @override
  PerchPalette copyWith({bool? isDark}) => this;

  @override
  PerchPalette lerp(ThemeExtension<PerchPalette>? other, double t) {
    if (other is! PerchPalette) return this;
    return PerchPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      pine: Color.lerp(pine, other.pine, t)!,
      pineDeep: Color.lerp(pineDeep, other.pineDeep, t)!,
      pineSoft: Color.lerp(pineSoft, other.pineSoft, t)!,
      pineMist: Color.lerp(pineMist, other.pineMist, t)!,
      primaryFill: Color.lerp(primaryFill, other.primaryFill, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      cream: Color.lerp(cream, other.cream, t)!,
      creamDeep: Color.lerp(creamDeep, other.creamDeep, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      line: Color.lerp(line, other.line, t)!,
      lineStrong: Color.lerp(lineStrong, other.lineStrong, t)!,
      terracotta: Color.lerp(terracotta, other.terracotta, t)!,
      terracottaDeep: Color.lerp(terracottaDeep, other.terracottaDeep, t)!,
      terracottaSoft: Color.lerp(terracottaSoft, other.terracottaSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      whatsappFg: Color.lerp(whatsappFg, other.whatsappFg, t)!,
      whatsappBg: Color.lerp(whatsappBg, other.whatsappBg, t)!,
      overlaySurface: Color.lerp(overlaySurface, other.overlaySurface, t)!,
      cardShadow: t < 0.5 ? cardShadow : other.cardShadow,
    );
  }
}

extension PerchPaletteContext on BuildContext {
  PerchPalette get palette =>
      Theme.of(this).extension<PerchPalette>() ?? PerchPalette.light;
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}

const SystemUiOverlayStyle kLightSystemBars = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

const SystemUiOverlayStyle kDarkSystemBars = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.dark,
  systemNavigationBarContrastEnforced: false,
);

ThemeData buildPerchTheme({Brightness brightness = Brightness.light}) {
  final isDark = brightness == Brightness.dark;
  final p = isDark ? PerchPalette.dark : PerchPalette.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.pine,
    onPrimary: p.primaryText,
    primaryContainer: p.pineSoft,
    onPrimaryContainer: isDark ? p.ink : p.pineDeep,
    secondary: p.terracotta,
    onSecondary: Colors.white,
    secondaryContainer: p.terracottaSoft,
    onSecondaryContainer: isDark ? p.terracottaDeep : const Color(0xFF5B2A15),
    tertiary: isDark ? const Color(0xFF7CB2D6) : const Color(0xFF3D6582),
    onTertiary: Colors.white,
    tertiaryContainer: isDark ? const Color(0xFF1B3040) : const Color(0xFFE7F0F6),
    onTertiaryContainer: isDark ? const Color(0xFFC5E1F2) : const Color(0xFF1C3A4D),
    error: p.danger,
    onError: Colors.white,
    errorContainer: p.dangerSoft,
    onErrorContainer: isDark ? p.danger : const Color(0xFF5B1D14),
    surface: p.surface,
    onSurface: p.ink,
    surfaceContainerLowest: p.surface,
    surfaceContainerLow: p.cream,
    surfaceContainer: p.cream,
    surfaceContainerHigh: p.creamDeep,
    surfaceContainerHighest: p.creamDeep,
    onSurfaceVariant: p.muted,
    outline: p.lineStrong,
    outlineVariant: p.line,
    shadow: const Color(0xFF0A140F),
    scrim: const Color(0xFF070D0A),
    inverseSurface: isDark ? const Color(0xFFF2EDE4) : PerchColors.ink,
    onInverseSurface: isDark ? const Color(0xFF16201B) : const Color(0xFFF4F0E8),
    inversePrimary: const Color(0xFFA9D3BC),
    surfaceTint: Colors.transparent,
  );

  final textTheme = TextTheme(
    displayLarge: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 48,
      fontWeight: FontWeight.w600,
      height: 1.02,
      letterSpacing: -1.4,
      color: p.ink,
    ),
    displayMedium: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 40,
      fontWeight: FontWeight.w600,
      height: 1.04,
      letterSpacing: -1.2,
      color: p.ink,
    ),
    displaySmall: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 32,
      fontWeight: FontWeight.w600,
      height: 1.08,
      letterSpacing: -0.8,
      color: p.ink,
    ),
    headlineLarge: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 30,
      fontWeight: FontWeight.w600,
      height: 1.08,
      letterSpacing: -0.7,
      color: p.ink,
    ),
    headlineMedium: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 26,
      fontWeight: FontWeight.w600,
      height: 1.1,
      letterSpacing: -0.5,
      color: p.ink,
    ),
    headlineSmall: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 22,
      fontWeight: FontWeight.w600,
      height: 1.12,
      letterSpacing: -0.3,
      color: p.ink,
    ),
    titleLarge: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.15,
      letterSpacing: -0.2,
      color: p.ink,
    ),
    titleMedium: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 16,
      fontWeight: FontWeight.w700,
      height: 1.3,
      color: p.ink,
    ),
    titleSmall: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 14,
      fontWeight: FontWeight.w700,
      height: 1.3,
      color: p.ink,
    ),
    bodyLarge: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 15.5,
      fontWeight: FontWeight.w500,
      height: 1.5,
      color: p.ink,
    ),
    bodyMedium: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.5,
      color: p.ink,
    ),
    bodySmall: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      height: 1.45,
      color: p.muted,
    ),
    labelLarge: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 14.5,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: 0.1,
      color: p.ink,
    ),
    labelMedium: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: 0.1,
      color: p.ink,
    ),
    labelSmall: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      height: 1.2,
      letterSpacing: 0.1,
      color: p.muted,
    ),
  );

  final roundedBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: p.line),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: <ThemeExtension<dynamic>>[p],
    scaffoldBackgroundColor: p.cream,
    canvasColor: p.cream,
    fontFamily: 'Manrope',
    textTheme: textTheme,
    splashFactory: InkRipple.splashFactory,
    visualDensity: VisualDensity.standard,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.cream,
      foregroundColor: p.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
        color: p.ink,
        letterSpacing: -0.1,
      ),
      iconTheme: IconThemeData(color: p.ink, size: 23),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        color: p.faint,
      ),
      labelStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: p.muted,
      ),
      floatingLabelStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: p.pine,
      ),
      prefixIconColor: p.muted,
      suffixIconColor: p.muted,
      prefixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 46),
      suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      border: roundedBorder,
      enabledBorder: roundedBorder,
      disabledBorder: roundedBorder,
      focusedBorder: roundedBorder.copyWith(
        borderSide: BorderSide(color: p.pine, width: 1.6),
      ),
      errorBorder: roundedBorder.copyWith(
        borderSide: BorderSide(color: p.danger, width: 1.2),
      ),
      focusedErrorBorder: roundedBorder.copyWith(
        borderSide: BorderSide(color: p.danger, width: 1.6),
      ),
      errorStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: p.danger,
        height: 1.3,
      ),
      helperStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: p.muted,
        height: 1.35,
      ),
      helperMaxLines: 2,
      errorMaxLines: 2,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primaryFill,
        foregroundColor: p.primaryText,
        disabledBackgroundColor: p.lineStrong,
        disabledForegroundColor: isDark ? p.faint : Colors.white,
        minimumSize: const Size(0, 54),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
        elevation: 0,
        splashFactory: InkRipple.splashFactory,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.pine,
        backgroundColor: p.surface,
        minimumSize: const Size(0, 54),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        side: BorderSide(color: p.lineStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.pine,
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.ink,
        highlightColor: p.pineSoft,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark ? const Color(0xFF26362F) : PerchColors.ink,
      contentTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: Color(0xFFFFFBF4),
        height: 1.35,
      ),
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isDark
            ? BorderSide(color: p.lineStrong)
            : BorderSide.none,
      ),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actionTextColor: const Color(0xFFF3B18E),
      showCloseIcon: false,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      modalBackgroundColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: isDark ? BorderSide(color: p.line) : BorderSide.none,
      ),
      titleTextStyle: TextStyle(
        fontFamily: 'Fraunces',
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 1.12,
        letterSpacing: -0.4,
        color: p.ink,
      ),
      contentTextStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        height: 1.5,
        color: p.muted,
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: const Color(0x44060D09),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.line),
      ),
      textStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: p.ink,
      ),
      iconColor: p.ink,
    ),
    dividerTheme: DividerThemeData(
      color: p.line,
      thickness: 1,
      space: 1,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: isDark ? p.surfaceElevated : PerchColors.ink,
        borderRadius: BorderRadius.circular(10),
        border: isDark ? Border.all(color: p.lineStrong) : null,
      ),
      textStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: Color(0xFFFFFBF4),
      ),
      waitDuration: const Duration(milliseconds: 450),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.pine,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.pine,
      selectionColor: p.pine.withValues(alpha: 0.24),
      selectionHandleColor: p.pine,
    ),
  );
}

/// Shared soft card shadow (kept subtle so the UI feels light, not heavy).
const List<BoxShadow> kSoftShadow = <BoxShadow>[
  BoxShadow(color: Color(0x1214261E), blurRadius: 24, offset: Offset(0, 10)),
  BoxShadow(color: Color(0x0814261E), blurRadius: 4, offset: Offset(0, 2)),
];
