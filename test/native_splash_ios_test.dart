import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('iOS launch screen uses the navy field and SplashMark', () {
    final xml = _read('ios/Runner/Base.lproj/LaunchScreen.storyboard');
    expect(xml, contains('red="0.0431372549"'));
    expect(xml, contains('green="0.0862745098"'));
    expect(xml, contains('blue="0.1333333333"'));
    expect(xml, contains('image="SplashMark"'));
    expect(xml, contains('preserves-vector-representation="YES"'));
    expect(xml, isNot(contains('image="LaunchImage"')));
    expect(xml, contains('width="108"'));
    expect(xml, contains('height="108"'));
    expect(xml, contains('firstAttribute="width" constant="108"'));
    expect(xml, contains('firstAttribute="height" constant="108"'));
  });

  test('SplashMark is a vector PDF at 108pt', () {
    final json = _read(
      'ios/Runner/Assets.xcassets/SplashMark.imageset/Contents.json',
    );
    expect(json, contains('SplashMark.pdf'));
    expect(json, contains('preserves-vector-representation'));
    expect(json, contains('template-rendering-intent'));
    expect(json, contains('original'));
    final pdf = File(
      'ios/Runner/Assets.xcassets/SplashMark.imageset/SplashMark.pdf',
    );
    expect(pdf.existsSync(), isTrue);
    final bytes = pdf.readAsBytesSync();
    expect(bytes.take(4), [0x25, 0x50, 0x44, 0x46]);
    expect(latin1.decode(bytes), contains('/MediaBox [0 0 108 108]'));
  });
}
