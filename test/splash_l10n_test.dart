import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/l10n/app_localizations.dart';

void main() {
  test('splash copy exists in English and Kiswahili', () {
    for (final locale in const [Locale('en'), Locale('sw')]) {
      final l = lookupAppLocalizations(locale);
      expect(l.splash_starting, isNotEmpty);
      expect(l.splash_stage_opening_ledger, isNotEmpty);
      expect(l.splash_stage_preparing, isNotEmpty);
      expect(l.splash_stage_finishing, isNotEmpty);
      expect(l.splash_stage_stalled, isNotEmpty);
      expect(l.splash_tagline, isNotEmpty);
    }
  });
}
