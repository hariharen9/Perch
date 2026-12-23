import 'package:flutter/services.dart';

/// One global haptic switch, kept in sync with Settings so "Haptic feedback"
/// turns off every tap in the app at once.
abstract final class PerchHaptics {
  static bool enabled = true;

  static void selectionClick() {
    if (enabled) HapticFeedback.selectionClick();
  }

  static void light() {
    if (enabled) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (enabled) HapticFeedback.mediumImpact();
  }
}
