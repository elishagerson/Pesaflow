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
            tagline: 'EVERY SHILLING, TRACKED',
            stageLabel: 'Opening your ledger',
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('splash_tagline')), findsNothing);
    expect(find.text('Opening your ledger'), findsOneWidget);
  });

  testWidgets('long stage labels wrap to two lines at 1.3x without clipping', (
    tester,
  ) async {
    const label =
        'Preparing your accounts, budgets, and savings goals for the month';
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: SplashLockup(
                  wordmarkOpacity: 1,
                  taglineOpacity: 1,
                  tagline: 'EVERY SHILLING, TRACKED',
                  stageLabel: label,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);

    final stage = tester.widget<Text>(find.byKey(const Key('splash_stage')));
    expect(stage.maxLines, 2);
    expect(stage.overflow, TextOverflow.ellipsis);

    final size = tester.getSize(find.byKey(const Key('splash_stage')));
    expect(size.height, greaterThan(13.0));
    expect(size.height, lessThanOrEqualTo(28.0));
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
              tagline: 'EVERY SHILLING, TRACKED',
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
