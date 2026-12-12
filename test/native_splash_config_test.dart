// test/native_splash_config_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('android launch field is brand navy in both themes', () {
    expect(
      _read('android/app/src/main/res/values/colors.xml'),
      contains('#0B1622'),
    );
    expect(
      _read('android/app/src/main/res/values-night/colors.xml'),
      contains('#0B1622'),
    );
  });

  test(
    'android pre-12 launch uses the ring-only mark, not the launcher icon',
    () {
      for (final path in [
        'android/app/src/main/res/drawable/launch_background.xml',
        'android/app/src/main/res/drawable-v21/launch_background.xml',
      ]) {
        final xml = _read(path);
        expect(xml, contains('@drawable/splash_mark'));
        expect(xml, isNot(contains('@mipmap/launcher_icon')));
      }
    },
  );

  test('android 12+ uses a transparent animated icon over the field', () {
    final xml = _read('android/app/src/main/res/values-v31/styles.xml');
    expect(xml, contains('windowSplashScreenBackground'));
    expect(xml, contains('@drawable/splash_transparent'));
    expect(xml, contains('windowSplashScreenIconBackgroundColor'));
  });
}
