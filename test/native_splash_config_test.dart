// test/native_splash_config_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('android launch field is the slate surface in both themes', () {
    expect(
      _read('android/app/src/main/res/values/colors.xml'),
      contains('#11141A'),
    );
    expect(
      _read('android/app/src/main/res/values-night/colors.xml'),
      contains('#11141A'),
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
    expect(xml, contains('android:windowBackground'));
    expect(xml, contains('@color/splash_background'));
  });

  test('android adaptive icon background matches the brand field', () {
    expect(
      _read('pubspec.yaml'),
      contains('adaptive_icon_background: "#11141A"'),
    );
    expect(
      _read('android/app/src/main/res/values/colors.xml'),
      contains('<color name="ic_launcher_background">#11141A</color>'),
    );
  });

  test('splash_mark is the ring-only 108dp vector at 22% white', () {
    final xml = _read('android/app/src/main/res/drawable/splash_mark.xml');
    expect(xml, contains('android:width="108dp"'));
    expect(xml, contains('android:height="108dp"'));
    expect(
      xml,
      contains(
        'android:pathData="M54,17.28 A36.72,36.72 0 1,1 54,90.72 A36.72,36.72 0 1,1 54,17.28"',
      ),
    );
    expect(xml, contains('android:strokeColor="#F8FAFC"'));
    expect(xml, contains('android:strokeAlpha="0.22"'));
    expect(xml, contains('android:strokeWidth="4.5"'));
    expect(xml, contains('android:strokeLineCap="round"'));
    expect(xml, isNot(contains('@mipmap/launcher_icon')));
    expect(xml, isNot(contains('android:fillColor="#')));
  });
}
