import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/boot/boot_controller.dart';
import 'package:pesaflow/presentation/splash/pesa_splash.dart';
import 'package:pesaflow/presentation/splash/splash_gate.dart';

class _Harness extends StatefulWidget {
  final BootController boot;
  const _Harness({required this.boot});
  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  bool dismissed = false;
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: SplashGate(
        bootController: widget.boot,
        dismissed: dismissed,
        onComplete: () => setState(() => dismissed = true),
        child: const Scaffold(body: Text('app')),
      ),
    );
  }
}

void main() {
  testWidgets('splash covers the app then fades out after completion', (
    tester,
  ) async {
    final boot = BootController()..ready();
    await tester.pumpWidget(_Harness(boot: boot));
    expect(find.byType(PesaSplash), findsOneWidget);
    expect(find.text('app'), findsOneWidget);

    // PesaSplash completes after 1200ms and invokes onComplete, which flips
    // the gate to dismissed and starts the 220ms handoff fade.
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(PesaSplash), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(find.byType(PesaSplash), findsNothing);
    expect(find.text('app'), findsOneWidget);
  });
}
