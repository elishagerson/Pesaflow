import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

/// Returns the bytes of the single content stream, i.e. everything between
/// `stream\n` and the following `endstream`.
String _contentStream(String pdf) {
  const open = 'stream\n';
  final start = pdf.indexOf(open) + open.length;
  final end = pdf.indexOf('endstream', start);
  return pdf.substring(start, end);
}

void main() {
  test('iOS launch screen uses the slate field and SplashMark', () {
    final xml = _read('ios/Runner/Base.lproj/LaunchScreen.storyboard');
    expect(xml, contains('red="0.0666666667"'));
    expect(xml, contains('green="0.0784313725"'));
    expect(xml, contains('blue="0.1019607843"'));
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
    final pdfFile = File(
      'ios/Runner/Assets.xcassets/SplashMark.imageset/SplashMark.pdf',
    );
    expect(pdfFile.existsSync(), isTrue);
    final bytes = pdfFile.readAsBytesSync();
    expect(bytes.take(4), [0x25, 0x50, 0x44, 0x46]);
    final pdf = latin1.decode(bytes);
    expect(pdf, contains('/MediaBox [0 0 108 108]'));
  });

  test('SplashMark content stream paints the ring with the right geometry', () {
    final pdf = latin1.decode(
      File('ios/Runner/Assets.xcassets/SplashMark.imageset/SplashMark.pdf')
          .readAsBytesSync(),
    );
    final stream = _contentStream(pdf);

    // A blank or non-painting PDF cannot pass: there must be a real stroke
    // operator on its own line, and the stream must close with S then Q.
    expect(RegExp(r'(^|\n)S(\n|$)').hasMatch(stream), isTrue);
    expect(stream, endsWith('S\nQ\n'));
    expect(stream, contains('1 J 1 j')); // round caps and joins
    expect(stream, contains('0.9725 0.9804 0.9882 RG')); // #F8FAFC
    expect(stream, contains('4.5 w'));
    expect(pdf, contains('/ca 0.22'));
    expect(pdf, contains('/CA 0.22'));

    // Ring geometry from android/app/src/main/res/drawable/splash_mark.xml:
    // centre (54,54), radius 36.72. Pin the complete path, not fragments, so a
    // byte-length-preserving mutation of any control point or endpoint fails.
    expect(stream, startsWith('q\n'));
    expect(stream, contains('\n/GS1 gs\n'));
    expect(stream, contains('54 17.28 m'));
    expect(stream, contains('74.2799 17.28 90.72 33.7201 90.72 54 c'));
    expect(stream, contains('90.72 74.2799 74.2799 90.72 54 90.72 c'));
    expect(stream, contains('33.7201 90.72 17.28 74.2799 17.28 54 c'));
    expect(stream, contains('17.28 33.7201 33.7201 17.28 54 17.28 c'));

    // Structurally clean stream length: the declared /Length must equal the
    // real number of bytes between `stream\n` and `endstream`, including the
    // EOL that terminates the last operator.
    final declaredLength = int.parse(
      RegExp(r'/Length (\d+)').firstMatch(pdf)!.group(1)!,
    );
    expect(declaredLength, stream.length);
    expect(stream, endsWith('S\nQ\n'));

    // Coherent xref/startxref: startxref names the xref table, every in-use
    // xref entry points at its object header, and the file is terminated.
    final startxref = int.parse(
      RegExp(r'startxref\n(\d+)\n').firstMatch(pdf)!.group(1)!,
    );
    expect(pdf.substring(startxref, startxref + 'xref'.length), 'xref');
    final xref = pdf.substring(startxref);
    final section = RegExp(r'xref\n0 (\d+)\n').firstMatch(xref)!;
    final count = int.parse(section.group(1)!);
    final entries = xref
        .substring(section.end)
        .split('\n')
        .take(count)
        .toList();
    expect(entries, hasLength(count));
    for (var object = 1; object < count; object++) {
      final offset = int.parse(entries[object].substring(0, 10));
      expect(
        pdf.substring(offset).startsWith('$object 0 obj'),
        isTrue,
        reason: 'xref entry for object $object points at $offset',
      );
    }
    expect(pdf.trimRight(), endsWith('%%EOF'));
  });
}
