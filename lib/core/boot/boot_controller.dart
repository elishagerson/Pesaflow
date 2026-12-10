import 'package:flutter/foundation.dart';

enum BootStage { openingLedger, preparing, finishing, ready, stalled }

class BootController extends ChangeNotifier {
  BootStage _stage = BootStage.openingLedger;

  BootStage get stage => _stage;
  bool get isReady => _stage == BootStage.ready;
  bool get isStalled => _stage == BootStage.stalled;
  bool get isSettled => isReady || isStalled;

  void setStage(BootStage next) {
    if (next == _stage || _stage == BootStage.ready) return;
    if (_stage == BootStage.stalled && next != BootStage.ready) return;
    if (next != BootStage.ready &&
        next != BootStage.stalled &&
        next.index < _stage.index) {
      return;
    }
    _stage = next;
    notifyListeners();
  }

  void ready() => setStage(BootStage.ready);
  void stall() => setStage(BootStage.stalled);
}
