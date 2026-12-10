// test/boot_controller_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/core/boot/boot_controller.dart';

void main() {
  test('starts at openingLedger and advances without regressing', () {
    final c = BootController();
    var notifications = 0;
    c.addListener(() => notifications++);

    expect(c.stage, BootStage.openingLedger);
    c.setStage(BootStage.preparing);
    c.setStage(BootStage.preparing);
    c.setStage(BootStage.openingLedger);
    c.setStage(BootStage.finishing);

    expect(c.stage, BootStage.finishing);
    expect(notifications, 2);
  });

  test('ready is terminal for normal stages but stall can arrive first', () {
    final c = BootController();
    c.ready();
    c.setStage(BootStage.preparing);
    expect(c.stage, BootStage.ready);

    final d = BootController();
    d.stall();
    expect(d.isStalled, isTrue);
    d.ready();
    expect(d.stage, BootStage.ready);
    expect(d.isStalled, isFalse);
    expect(d.isSettled, isTrue);
  });

  test('stall after ready is ignored and notifications fire once', () {
    final c = BootController();
    var notifications = 0;
    c.addListener(() => notifications++);
    c.ready();
    c.ready();
    c.stall();
    expect(c.stage, BootStage.ready);
    expect(notifications, 1);
  });
}
