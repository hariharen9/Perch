import 'package:flutter/services.dart';

import 'formatters.dart';

/// Formats whole numbers with thousands separators as the user types.
/// Used for price (max 12 digits) and area in square feet. Prices in rupees
/// use Indian 2-2-3 grouping (1,25,00,000) when [indian] is true.
class GroupedNumberInputFormatter extends TextInputFormatter {
  const GroupedNumberInputFormatter({
    this.maxDigits = 12,
    this.indian = false,
  });

  final int maxDigits;
  final bool indian;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > maxDigits) return oldValue;
    final formatted = groupDigits(digits, indian: indian);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Allows up to two whole digits and one optional decimal digit (2, 12, 1.5).
class SmallDecimalInputFormatter extends TextInputFormatter {
  const SmallDecimalInputFormatter();

  static final RegExp _pattern = RegExp(r'^\d{0,2}(\.\d?)?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    if (!_pattern.hasMatch(newValue.text)) return oldValue;
    return newValue;
  }
}
