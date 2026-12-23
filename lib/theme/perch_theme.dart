import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Perch's palette: warm paper, deep pine, and a touch of terracotta.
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

ThemeData buildPerchTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: PerchColors.pine,
    onPrimary: Color(0xFFFFFBF4),
    primaryContainer: PerchColors.pineSoft,
    onPrimaryContainer: PerchColors.pineDeep,
    secondary: PerchColors.terracotta,
    onSecondary: Colors.white,
    secondaryContainer: PerchColors.terracottaSoft,
    onSecondaryContainer: Color(0xFF5B2A15),
    tertiary: Color(0xFF3D6582),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFE7F0F6),
    onTertiaryContainer: Color(0xFF1C3A4D),
    error: PerchColors.danger,
    onError: Colors.white,
    errorContainer: PerchColors.dangerSoft,
    onErrorContainer: Color(0xFF5B1D14),
    surface: PerchColors.surface,
    onSurface: PerchColors.ink,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Color(0xFFFCFAF6),
    surfaceContainer: PerchColors.cream,
    surfaceContainerHigh: PerchColors.creamDeep,
    surfaceContainerHighest: PerchColors.creamDeep,
    onSurfaceVariant: PerchColors.muted,
    outline: PerchColors.lineStrong,
    outlineVariant: PerchColors.line,
    shadow: Color(0xFF14261E),
    scrim: Color(0xFF0E1A15),
    inverseSurface: PerchColors.ink,
    onInverseSurface: Color(0xFFF4F0E8),
    inversePrimary: Color(0xFFA9D3BC),
    surfaceTint: Colors.transparent,
  );

  const textTheme = TextTheme(
    displayLarge: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 48,
      fontWeight: FontWeight.w600,
      height: 1.02,
      letterSpacing: -1.4,
      color: PerchColors.ink,
    ),
    displayMedium: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 40,
      fontWeight: FontWeight.w600,
      height: 1.04,
      letterSpacing: -1.2,
      color: PerchColors.ink,
    ),
    displaySmall: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 32,
      fontWeight: FontWeight.w600,
      height: 1.08,
      letterSpacing: -0.8,
      color: PerchColors.ink,
    ),
    headlineLarge: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 30,
      fontWeight: FontWeight.w600,
      height: 1.08,
      letterSpacing: -0.7,
      color: PerchColors.ink,
    ),
    headlineMedium: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 26,
      fontWeight: FontWeight.w600,
      height: 1.1,
      letterSpacing: -0.5,
      color: PerchColors.ink,
    ),
    headlineSmall: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 22,
      fontWeight: FontWeight.w600,
      height: 1.12,
      letterSpacing: -0.3,
      color: PerchColors.ink,
    ),
    titleLarge: TextStyle(
      fontFamily: 'Fraunces',
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.15,
      letterSpacing: -0.2,
      color: PerchColors.ink,
    ),
    titleMedium: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 16,
      fontWeight: FontWeight.w700,
      height: 1.3,
      color: PerchColors.ink,
    ),
    titleSmall: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 14,
      fontWeight: FontWeight.w700,
      height: 1.3,
      color: PerchColors.ink,
    ),
    bodyLarge: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 15.5,
      fontWeight: FontWeight.w500,
      height: 1.5,
      color: PerchColors.ink,
    ),
    bodyMedium: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.5,
      color: PerchColors.ink,
    ),
    bodySmall: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      height: 1.45,
      color: PerchColors.muted,
    ),
    labelLarge: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 14.5,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: 0.1,
      color: PerchColors.ink,
    ),
    labelMedium: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: 0.1,
      color: PerchColors.ink,
    ),
    labelSmall: TextStyle(
      fontFamily: 'Manrope',
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      height: 1.2,
      letterSpacing: 0.1,
      color: PerchColors.muted,
    ),
  );

  final roundedBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: PerchColors.line),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: PerchColors.cream,
    canvasColor: PerchColors.cream,
    fontFamily: 'Manrope',
    textTheme: textTheme,
    splashFactory: InkRipple.splashFactory,
    visualDensity: VisualDensity.standard,
    appBarTheme: const AppBarTheme(
      backgroundColor: PerchColors.cream,
      foregroundColor: PerchColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
        color: PerchColors.ink,
        letterSpacing: -0.1,
      ),
      iconTheme: IconThemeData(color: PerchColors.ink, size: 23),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: PerchColors.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        color: PerchColors.faint,
      ),
      labelStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: PerchColors.muted,
      ),
      floatingLabelStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: PerchColors.pine,
      ),
      prefixIconColor: PerchColors.muted,
      suffixIconColor: PerchColors.muted,
      prefixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 46),
      suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      border: roundedBorder,
      enabledBorder: roundedBorder,
      disabledBorder: roundedBorder,
      focusedBorder: roundedBorder.copyWith(
        borderSide: const BorderSide(color: PerchColors.pine, width: 1.6),
      ),
      errorBorder: roundedBorder.copyWith(
        borderSide: const BorderSide(color: PerchColors.danger, width: 1.2),
      ),
      focusedErrorBorder: roundedBorder.copyWith(
        borderSide: const BorderSide(color: PerchColors.danger, width: 1.6),
      ),
      errorStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: PerchColors.danger,
        height: 1.3,
      ),
      helperStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: PerchColors.muted,
        height: 1.35,
      ),
      helperMaxLines: 2,
      errorMaxLines: 2,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PerchColors.pine,
        foregroundColor: const Color(0xFFFFFBF4),
        disabledBackgroundColor: PerchColors.lineStrong,
        disabledForegroundColor: Colors.white,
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
        foregroundColor: PerchColors.pine,
        backgroundColor: PerchColors.surface,
        minimumSize: const Size(0, 54),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        side: const BorderSide(color: PerchColors.lineStrong),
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
        foregroundColor: PerchColors.pine,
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
        foregroundColor: PerchColors.ink,
        highlightColor: PerchColors.pineSoft,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: PerchColors.ink,
      contentTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: Color(0xFFFFFBF4),
        height: 1.35,
      ),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
      backgroundColor: PerchColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      titleTextStyle: const TextStyle(
        fontFamily: 'Fraunces',
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 1.12,
        letterSpacing: -0.4,
        color: PerchColors.ink,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        height: 1.5,
        color: PerchColors.muted,
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: PerchColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 5,
      shadowColor: const Color(0x3314261E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: PerchColors.ink,
      ),
      iconColor: PerchColors.ink,
    ),
    dividerTheme: const DividerThemeData(
      color: PerchColors.line,
      thickness: 1,
      space: 1,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: PerchColors.ink,
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: Color(0xFFFFFBF4),
      ),
      waitDuration: const Duration(milliseconds: 450),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: PerchColors.pine,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: PerchColors.pine,
      selectionColor: PerchColors.pine.withValues(alpha: 0.22),
      selectionHandleColor: PerchColors.pine,
    ),
  );
}

/// Shared soft card shadow (kept subtle so the UI feels light, not heavy).
const List<BoxShadow> kSoftShadow = <BoxShadow>[
  BoxShadow(color: Color(0x1214261E), blurRadius: 24, offset: Offset(0, 10)),
  BoxShadow(color: Color(0x0814261E), blurRadius: 4, offset: Offset(0, 2)),
];
