import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/core/theme/launch_tokens.dart';
import 'package:pesaflow/presentation/splash/widgets/splash_lockup.dart';

void main() {
  testWidgets('renders the wordmark in the two slate brand tones', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SplashLockup(wordmarkOpacity: 1))),
    );

    final text = tester.widget<Text>(find.byKey(const Key('splash_wordmark')));
    final span = text.textSpan! as TextSpan;
    expect(span.children, hasLength(2));
    final pesa = span.children![0] as TextSpan;
    final flow = span.children![1] as TextSpan;
    expect(pesa.text, 'pesa');
    expect(flow.text, 'flow');
    expect(pesa.style!.color, LaunchTokens.light);
    expect(flow.style!.color, LaunchTokens.mark);
  });

  testWidgets('nothing sits beneath the wordmark', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SplashLockup(wordmarkOpacity: 1))),
    );

    // The lockup is the wordmark and nothing else: no tagline, no stage label.
    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets('rises eight pixels as it fades in', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SplashLockup(wordmarkOpacity: 0))),
    );
    final hidden = tester
        .widget<Transform>(
          find.ancestor(
            of: find.byKey(const Key('splash_wordmark')),
            matching: find.byType(Transform),
          ),
        )
        .transform
        .getTranslation()
        .y;
    expect(hidden, closeTo(8, 1e-6));

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SplashLockup(wordmarkOpacity: 1))),
    );
    final shown = tester
        .widget<Transform>(
          find.ancestor(
            of: find.byKey(const Key('splash_wordmark')),
            matching: find.byType(Transform),
          ),
        )
        .transform
        .getTranslation()
        .y;
    expect(shown, closeTo(0, 1e-6));
  });

  testWidgets('handles 1.3x text without overflow', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: const Scaffold(body: SplashLockup(wordmarkOpacity: 1)),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
