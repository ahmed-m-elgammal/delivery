import 'package:flutter/foundation.dart';

import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';

enum RiderStepProblem { none, wrongStep, notYours, failed }

/// One order screen: the card and its single next-step button. One tap is one
/// call; while it runs the button is busy and a second tap does nothing.
class RiderOrderViewModel extends ChangeNotifier {
  RiderOrderViewModel({required this._order, required this._actions});

  final RiderOrderActions _actions;
  RiderOrder _order;
  bool _busy = false;
  bool _changed = false;
  bool _disposed = false;
  RiderStepProblem _problem = RiderStepProblem.none;

  RiderOrder get order => _order;
  bool get busy => _busy;

  /// Something changed on the server, so the list behind must refresh.
  bool get changed => _changed;
  RiderStepProblem get problem => _problem;

  /// The step the button takes, or null when the bag has none.
  String? get nextAction => nextRiderAction(_order.status);

  /// Takes the next step. True when the bag moved.
  Future<bool> advance() async {
    final action = nextAction;
    if (_busy || action == null) return false;
    _busy = true;
    _problem = RiderStepProblem.none;
    notifyListeners();
    var moved = false;
    try {
      _order = await _actions.advance(_order.partId, action);
      _changed = true;
      moved = true;
    } on WrongStepException {
      _problem = RiderStepProblem.wrongStep;
      _changed = true;
    } on NotYourOrderException {
      _problem = RiderStepProblem.notYours;
      _changed = true;
    } catch (_) {
      _problem = RiderStepProblem.failed;
    } finally {
      _busy = false;
    }
    if (!_disposed) notifyListeners();
    return moved;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
