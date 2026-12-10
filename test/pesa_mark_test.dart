import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/presentation/splash/widgets/pesa_mark.dart';

void main() {
  test('mark geometry matches the spec at 108dp', () {
    expect(PesaMarkGeometry.ringRadius(108), closeTo(36.72, 0.01));
    final start = PesaMarkGeometry.slashStart(const Size(108, 108));
    final end = PesaMarkGeometry.slashEnd(const Size(108, 108));
    expect(start.dx, lessThan(54));
    expect(start.dy, greaterThan(54));
    expect(end.dx, greaterThan(54));
    expect(end.dy, lessThan(54));
    expect((end - start).distance, closeTo(36.72 * 0.64 * 1.4142, 0.2));
  });

  testWidgets('renders a decorative mark with no semantics', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: PesaMark())),
      ),
    );
    expect(find.byType(PesaMark), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('.')), findsNothing);
    handle.dispose();
  });
}
