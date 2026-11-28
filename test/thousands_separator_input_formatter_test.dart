import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/core/utils/thousands_separator_input_formatter.dart';

void main() {
  group('ThousandsSeparatorInputFormatter', () {
    final formatter = ThousandsSeparatorInputFormatter();

    test('formats digits as typed sequentially at the end', () {
      var val = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: '1',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      expect(val.text, '1');
      expect(val.selection.baseOffset, 1);

      val = formatter.formatEditUpdate(
        val,
        const TextEditingValue(
          text: '10',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      expect(val.text, '10');
      expect(val.selection.baseOffset, 2);

      val = formatter.formatEditUpdate(
        val,
        const TextEditingValue(
          text: '100',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      expect(val.text, '100');
      expect(val.selection.baseOffset, 3);

      val = formatter.formatEditUpdate(
        val,
        const TextEditingValue(
          text: '1000',
          selection: TextSelection.collapsed(offset: 4),
        ),
      );
      expect(val.text, '1,000');
      expect(val.selection.baseOffset, 5); // after the last 0

      val = formatter.formatEditUpdate(
        val,
        const TextEditingValue(
          text: '1,0000',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      expect(val.text, '10,000');
      expect(val.selection.baseOffset, 6);
    });

    test('preserves cursor position when inserting digits in the middle', () {
      // Starting with "1,000", cursor between '1' and ',' (offset 1: "1|,000")
      // User types '5' -> newValue: "15,000", cursor at offset 2 ("15|,000")
      final oldValue = const TextEditingValue(
        text: '1,000',
        selection: TextSelection.collapsed(offset: 1),
      );
      final newValue = const TextEditingValue(
        text: '15,000',
        selection: TextSelection.collapsed(offset: 2),
      );
      final result = formatter.formatEditUpdate(oldValue, newValue);
      expect(result.text, '15,000');
      expect(result.selection.baseOffset, 2); // cursor right after '5'
    });

    test('handles backspacing a comma gracefully', () {
      // User is at offset 2 in "1,|000" and presses backspace, removing the comma:
      // newValue is "1000" with cursor at offset 1: "1|000"
      final oldValue = const TextEditingValue(
        text: '1,000',
        selection: TextSelection.collapsed(offset: 2),
      );
      final newValue = const TextEditingValue(
        text: '1000',
        selection: TextSelection.collapsed(offset: 1),
      );
      final result = formatter.formatEditUpdate(oldValue, newValue);
      // It should delete the '1' before the comma, leaving 000 -> formatted as 0
      expect(result.text, '0');
    });

    test('handles deleting all characters to empty', () {
      final oldValue = const TextEditingValue(
        text: '5',
        selection: TextSelection.collapsed(offset: 1),
      );
      const newValue = TextEditingValue.empty;
      final result = formatter.formatEditUpdate(oldValue, newValue);
      expect(result.text, '');
      expect(result.selection.baseOffset, 0);
    });

    test('static format helper formats integers and strings cleanly', () {
      expect(ThousandsSeparatorInputFormatter.format(0), '0');
      expect(ThousandsSeparatorInputFormatter.format(500), '500');
      expect(ThousandsSeparatorInputFormatter.format(50000), '50,000');
      expect(ThousandsSeparatorInputFormatter.format(1234567), '1,234,567');
      expect(ThousandsSeparatorInputFormatter.format('50000'), '50,000');
      expect(ThousandsSeparatorInputFormatter.format('50,000'), '50,000');
      expect(ThousandsSeparatorInputFormatter.format(''), '');
      expect(ThousandsSeparatorInputFormatter.format(null), '');
    });
  });
}
