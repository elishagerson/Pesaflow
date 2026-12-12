import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/core/boot/lock_gate.dart';

void main() {
  test('lock overlay never appears during the splash', () {
    expect(
      shouldShowLockOverlay(
        splashDismissed: false,
        lockEnabled: true,
        authenticated: false,
      ),
      isFalse,
    );
    expect(
      shouldShowLockOverlay(
        splashDismissed: true,
        lockEnabled: true,
        authenticated: false,
      ),
      isTrue,
    );
    expect(
      shouldShowLockOverlay(
        splashDismissed: true,
        lockEnabled: true,
        authenticated: true,
      ),
      isFalse,
    );
  });
}
