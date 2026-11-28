import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// A [TextInputFormatter] that formats integer amounts with comma separators
/// in real time as the user types (e.g. `10000` -> `10,000`).
///
/// Handles:
/// - Insertion of digits anywhere in the text with precise cursor tracking.
/// - Backspace / delete anywhere, including backspacing across comma boundaries.
/// - Static formatting helper [format] for prefilled controller text and presets.
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  static final NumberFormat _formatter = NumberFormat('#,###', 'en_US');

  /// Formats an integer or raw numeric string with commas (e.g. `50000` -> `50,000`).
  static String format(dynamic value) {
    if (value == null) return '';
    if (value is int) {
      if (value <= 0) return '0';
      return _formatter.format(value);
    }
    final str = value.toString().replaceAll(RegExp(r'[^\d]'), '');
    if (str.isEmpty) return '';
    final parsed = int.tryParse(str);
    if (parsed == null) return '';
    return _formatter.format(parsed);
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    String digitsOnly = newValue.text.replaceAll(RegExp(r'[^\d]'), '');
    if (digitsOnly.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    int digitsBeforeCursor = newValue.selection.baseOffset >= 0
        ? newValue.text
              .substring(
                0,
                newValue.selection.baseOffset.clamp(0, newValue.text.length),
              )
              .replaceAll(RegExp(r'[^\d]'), '')
              .length
        : digitsOnly.length;

    // Handle backspace when the user deletes a comma separator
    final oldDigits = oldValue.text.replaceAll(RegExp(r'[^\d]'), '');
    if (oldValue.text.length == newValue.text.length + 1 &&
        digitsOnly == oldDigits &&
        digitsBeforeCursor > 0) {
      // Only a comma was removed by backspace: remove the digit before that comma
      final indexToRemove = digitsBeforeCursor - 1;
      digitsOnly =
          digitsOnly.substring(0, indexToRemove) +
          digitsOnly.substring(indexToRemove + 1);
      digitsBeforeCursor--;
    }

    if (digitsOnly.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final number = int.tryParse(digitsOnly);
    if (number == null) {
      return oldValue;
    }

    final formatted = _formatter.format(number);

    // Find the offset in the newly formatted string corresponding to digitsBeforeCursor
    int newCursorOffset = 0;
    int digitCount = 0;
    for (int i = 0; i < formatted.length; i++) {
      if (digitCount >= digitsBeforeCursor) {
        break;
      }
      if (RegExp(r'\d').hasMatch(formatted[i])) {
        digitCount++;
      }
      newCursorOffset = i + 1;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: newCursorOffset.clamp(0, formatted.length),
      ),
    );
  }
}
