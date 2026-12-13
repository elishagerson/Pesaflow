import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/presentation/common/widgets/motion/pesa_loader.dart';

void main() {
  test('the three profiles have the intended silhouettes', () {
    expect(PesaLoaderShapes.radius(PesaLoaderShape.ring, 0), closeTo(1, 0.001));
    expect(
      PesaLoaderShapes.radius(PesaLoaderShape.ring, math.pi / 2),
      closeTo(1, 0.001),
    );
    expect(
      PesaLoaderShapes.radius(PesaLoaderShape.burst, 0),
      closeTo(1.16, 0.001),
    );
    expect(
      PesaLoaderShapes.radius(PesaLoaderShape.burst, math.pi / 6),
      closeTo(0.84, 0.001),
    );
    expect(
      PesaLoaderShapes.radius(PesaLoaderShape.square, 0),
      closeTo(0.70, 0.001),
    );
    expect(
      PesaLoaderShapes.radius(PesaLoaderShape.square, math.pi / 4),
      closeTo(0.99, 0.001),
    );
  });

  test('morph radius stays finite across the cycle', () {
    for (var p = 0.0; p <= 1.0; p += 0.05) {
      for (var i = 0; i < 24; i++) {
        final r = PesaLoaderShapes.morphRadius(p, math.pi * 2 * i / 24);
        expect(r.isFinite, isTrue);
        expect(r, greaterThan(0));
      }
    }
  });

  testWidgets('renders decoratively and freezes for reduced motion', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: PesaLoader(reduceMotion: true))),
      ),
    );
    expect(find.byType(PesaLoader), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('.')), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    handle.dispose();
  });
}
