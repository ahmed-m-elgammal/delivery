import 'package:flutter/foundation.dart';

import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';

enum RiderStepProblem { none, wrongStep, notYours, afterPickup, failed }

/// One order screen: the card, its single next-step button, and the way to hand
/// the order back. One tap is one call; while it runs the button is busy and a
/// second tap does nothing.
class RiderOrderViewModel extends ChangeNotifier {
  RiderOrderViewModel({required this._order, required this._actions});

  final RiderOrderActions _actions;
  RiderOrder _order;
  bool _busy = false;
  bool _changed = false;
  bool _dropped = false;
  bool _refusedPastPickup = false;
  bool _disposed = false;
  RiderStepProblem _problem = RiderStepProblem.none;

  RiderOrder get order => _order;
  bool get busy => _busy;

  /// Something changed on the server, so the list behind must refresh.
  bool get changed => _changed;

  /// The order is no longer his: the screen closes and the list reloads.
  bool get dropped => _dropped;

  RiderStepProblem get problem => _problem;

  /// The step the button takes, or null when the bag has none.
  String? get nextAction => nextRiderAction(_order.status);

  /// Whether the way out of this order is still open (0155). The client uses
  /// the same rule the server enforces, so it never offers a control that can
  /// only fail: the bag is before pickup, the order's fee is not ledgered yet
  /// (which is what the ledger row the server refuses on means), and the server
  /// has not already told us it moved on. The server stays the authority; this
  /// only decides what is drawn.
  bool get canDrop =>
      !_dropped && !pastPickup && dropAllowedStatuses.contains(_order.status);

  /// The order is past the line Ali drew: picked up or later, or its fee is
  /// already ledgered, or the server refused a drop because it got there first.
  /// Handing it back is a support call from here, and the screen says so
  /// instead of drawing an action that cannot succeed.
  bool get pastPickup =>
      _refusedPastPickup ||
      _order.deliveryFeeCollected ||
      !dropAllowedStatuses.contains(_order.status);

  /// How far through the delivery this bag is, 0 to 1, for the strip under the
  /// status word. It is a reading of the step the server sent, never a clock or
  /// a distance: a part still at placed or preparing is a third of the way,
  /// ready is a half, picked up is most of the way, on the way is the end.
  double get progress => switch (_order.status) {
    'placed' || 'accepted' || 'preparing' => 0.2,
    'ready' => 0.5,
    'picked_up' => 0.8,
    _ => 1,
  };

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

  /// Hands the whole order back to the pool. True when the server took it.
  Future<bool> drop() async {
    if (_busy || !canDrop) return false;
    _busy = true;
    _problem = RiderStepProblem.none;
    notifyListeners();
    var done = false;
    try {
      await _actions.drop(_order.partId);
      _dropped = true;
      _changed = true;
      done = true;
    } on AfterPickupException {
      // the order moved on under him: it is a support call from here, so the
      // action goes away and the line that replaces it says why
      _problem = RiderStepProblem.afterPickup;
      _refusedPastPickup = true;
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
    return done;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
