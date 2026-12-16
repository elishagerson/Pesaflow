import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/core/boot/boot_controller.dart';
import 'package:pesaflow/l10n/app_localizations.dart';
import 'package:pesaflow/presentation/splash/pesa_splash.dart';
import 'package:pesaflow/presentation/common/widgets/motion/pesa_loader.dart';
import 'package:pesaflow/presentation/splash/widgets/pesa_mark.dart';

Widget _wrap(Widget child, {bool reduced = false, double scale = 1.0}) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduced,
        textScaler: TextScaler.linear(scale),
      ),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('ready boot holds until the 1200ms brand beat', (tester) async {
    final boot = BootController()..ready();
    var completed = 0;
    await tester.pumpWidget(
      _wrap(PesaSplash(bootController: boot, onComplete: () => completed++)),
    );

    await tester.pump(const Duration(milliseconds: 1199));
    expect(completed, 0);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(completed, 1);
  });

  testWidgets('slow boot shows the loader then resolves when ready', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final boot = BootController();
    var completed = 0;
    await tester.pumpWidget(
      _wrap(PesaSplash(bootController: boot, onComplete: () => completed++)),
    );

    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump();
    expect(find.byType(PesaLoader), findsOneWidget);
    // The stage is announced, never printed.
    expect(find.bySemanticsLabel('Opening your ledger'), findsOneWidget);
    expect(find.text('Opening your ledger'), findsNothing);

    boot.ready();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    await tester.pump();
    expect(completed, 1);
    handle.dispose();
  });

  testWidgets('watchdog stall hands off after 500ms', (tester) async {
    final handle = tester.ensureSemantics();
    final boot = BootController();
    var completed = 0;
    await tester.pumpWidget(
      _wrap(PesaSplash(bootController: boot, onComplete: () => completed++)),
    );

    await tester.pump(const Duration(milliseconds: 1200));
    boot.stall();
    await tester.pump();
    expect(find.bySemanticsLabel('Starting offline'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(completed, 1);
    handle.dispose();
  });

  testWidgets('late ready after stall does not shorten the stalled handoff', (
    tester,
  ) async {
    final boot = BootController();
    var completed = 0;
    await tester.pumpWidget(
      _wrap(PesaSplash(bootController: boot, onComplete: () => completed++)),
    );

    await tester.pump(const Duration(milliseconds: 1200));
    boot.stall();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    boot.ready();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(completed, 0);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(completed, 1);
  });

  testWidgets(
    'reduced motion is static, skips haptics and completes after 500ms',
    (tester) async {
      final haptics = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments as String);
          }
          return null;
        },
      );
      final boot = BootController()..ready();
      var completed = 0;
      await tester.pumpWidget(
        _wrap(
          PesaSplash(bootController: boot, onComplete: () => completed++),
          reduced: true,
        ),
      );

      await tester.pump(const Duration(milliseconds: 499));
      expect(completed, 0);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      expect(completed, 1);
      expect(haptics, isEmpty);
    },
  );

  testWidgets('normal motion fires one settle haptic', (tester) async {
    final haptics = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments as String);
        }
        return null;
      },
    );
    final boot = BootController()..ready();
    await tester.pumpWidget(
      _wrap(PesaSplash(bootController: boot, onComplete: () {})),
    );
    await tester.pump(const Duration(milliseconds: 820));
    expect(haptics, hasLength(1));
    await tester.pump(const Duration(milliseconds: 380));
    await tester.pump();
    expect(haptics, hasLength(1));
  });

  testWidgets('announces one live starting label and excludes the art', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final boot = BootController();
    await tester.pumpWidget(
      _wrap(PesaSplash(bootController: boot, onComplete: () {})),
    );
    expect(find.bySemanticsLabel('PesaFlow is starting'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('pesaflow')), findsNothing);
    handle.dispose();
  });

  testWidgets('1.3x text does not overflow', (tester) async {
    final boot = BootController()..ready();
    await tester.pumpWidget(
      _wrap(PesaSplash(bootController: boot, onComplete: () {}), scale: 1.3),
    );
    await tester.pump(const Duration(milliseconds: 1200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the final mark frame lands on the complete mark', (
    tester,
  ) async {
    final boot = BootController()..ready();
    await tester.pumpWidget(
      _wrap(PesaSplash(bootController: boot, onComplete: () {})),
    );
    await tester.pump(const Duration(milliseconds: 1200));

    final mark = tester.widget<PesaMark>(find.byType(PesaMark));
    expect(mark.ringDraw, 1);
    expect(mark.slashProgress, 1);
    expect(mark.scale, closeTo(1, 1e-6));
  });

  testWidgets('the ring is still being inked mid-beat', (tester) async {
    final boot = BootController()..ready();
    await tester.pumpWidget(
      _wrap(PesaSplash(bootController: boot, onComplete: () {})),
    );
    await tester.pump(const Duration(milliseconds: 400));

    final mark = tester.widget<PesaMark>(find.byType(PesaMark));
    expect(mark.ringDraw, greaterThan(0));
    expect(mark.ringDraw, lessThan(1));
    expect(mark.slashProgress, 0);
  });

  testWidgets('reduced motion renders the complete mark at rest', (
    tester,
  ) async {
    final boot = BootController()..ready();
    await tester.pumpWidget(
      _wrap(PesaSplash(bootController: boot, onComplete: () {}), reduced: true),
    );

    final mark = tester.widget<PesaMark>(find.byType(PesaMark));
    expect(mark.ringDraw, 1);
    expect(mark.slashProgress, 1);
    expect(mark.scale, 1);
  });

  testWidgets('reduced motion slow boot shows a static loader and hands off', (
    tester,
  ) async {
    final boot = BootController();
    var completed = 0;
    await tester.pumpWidget(
      _wrap(
        PesaSplash(bootController: boot, onComplete: () => completed++),
        reduced: true,
      ),
    );

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.byType(PesaLoader), findsOneWidget);
    final loader = tester.widget<PesaLoader>(find.byType(PesaLoader));
    expect(loader.reduceMotion, isTrue);

    boot.ready();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    await tester.pump();
    expect(completed, 1);
  });
}
