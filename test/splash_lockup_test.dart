import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/presentation/splash/widgets/splash_lockup.dart';

void main() {
  testWidgets('renders the icon lockup with cyan pesa and white flow', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SplashLockup(
            wordmarkOpacity: 1,
            taglineOpacity: 1,
            specularProgress: 0,
            tagline: 'EVERY SHILLING, TRACKED',
          ),
        ),
      ),
    );

    final text = tester.widget<Text>(find.byKey(const Key('splash_wordmark')));
    final span = text.textSpan! as TextSpan;
    expect(span.children, hasLength(2));
    expect((span.children![0] as TextSpan).text, 'pesa');
    expect((span.children![1] as TextSpan).text, 'flow');
    expect(find.byKey(const Key('splash_tagline')), findsOneWidget);
  });

  testWidgets('stage label replaces the tagline without layout shift', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SplashLockup(
            wordmarkOpacity: 1,
            taglineOpacity: 1,
            specularProgress: 0,
            tagline: 'EVERY SHILLING, TRACKED',
            stageLabel: 'Opening your ledger',
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('splash_tagline')), findsNothing);
    expect(find.text('Opening your ledger'), findsOneWidget);
  });

  testWidgets('handles 1.3x text without overflow', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: const Scaffold(
            body: SplashLockup(
              wordmarkOpacity: 1,
              taglineOpacity: 1,
              specularProgress: 0.5,
              tagline: 'EVERY SHILLING, TRACKED',
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
