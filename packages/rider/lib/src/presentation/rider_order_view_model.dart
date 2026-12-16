import 'package:flutter/foundation.dart';

import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';
import '../domain/rider_refusal.dart';

enum RiderStepProblem {
  none,
  wrongStep,
  notYours,
  afterPickup,
  failed,
  alreadyRefused,
  refusalNotAllowed,
}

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
  bool _refused = false;
  bool _disposed = false;
  RiderStepProblem _problem = RiderStepProblem.none;

  RiderOrder get order => _order;
  bool get busy => _busy;

  /// Something changed on the server, so the list behind must refresh.
  bool get changed => _changed;

  /// The order is no longer his: the screen closes and the list reloads.
  bool get dropped => _dropped;

  /// The customer refused the food and it is recorded: the screen closes and
  /// the list reloads, the same as a dropped order.
  bool get refused => _refused;

  RiderStepProblem get problem => _problem;

  /// The step the button takes, or null when the bag has none.
  String? get nextAction => nextRiderAction(_order.status);

  /// Whether the customer can refuse this bag right now: the rider is at the
  /// door with the food (0214). Before pickup there is nothing to refuse, and
  /// after a refusal there is nothing left to record.
  ///
  /// A problem of any kind also closes it, and that is the point of the last
  /// term: after a failed step the screen still holds the card it loaded, so a
  /// bag cancelled underneath the rider would keep offering a refusal the
  /// server can only reject. wrongStep means someone moved the bag, notYours
  /// means it is not his to refuse, and failed means the state is unknown -
  /// none of those is a state to offer a control in. Same rule as [canDrop]
  /// twelve lines up: the client never draws an action that cannot succeed.
  bool get canRefuse =>
      !_busy && !_refused && !_dropped &&
      _problem == RiderStepProblem.none &&
      refusalAllowedStatuses.contains(_order.status);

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

  /// How many of the three steps are behind this bag, for the tracker under
  /// the status word: none until he has the food, the first two once he does
  /// (picking up is what turns the trip to the shop into the trip to the door),
  /// all three when the customer has it.
  int get stepsDone => switch (_order.status) {
    'picked_up' || 'on_the_way' => 2,
    'delivered' => 3,
    _ => 0,
  };

  /// The step the tracker highlights. A ready bag is still going to the shop,
  /// so the shop is the step in hand until the food is in the bag; after that
  /// it is the drop, and a delivered bag keeps the last step lit.
  int get stepActive => switch (_order.status) {
    'picked_up' || 'on_the_way' => 1,
    'delivered' => 2,
    _ => 0,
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

  /// Records that the customer refused the food, with the reason he picked.
  /// True when the server took it.
  Future<bool> refuse(String reasonCode) async {
    if (_busy || !canRefuse) return false;
    _busy = true;
    _problem = RiderStepProblem.none;
    notifyListeners();
    var done = false;
    try {
      await _actions.refuse(_order.partId, reasonCode);
      _refused = true;
      _changed = true;
      done = true;
    } on RefusalAlreadyRecordedException {
      _problem = RiderStepProblem.alreadyRefused;
      _changed = true;
    } on RefusalReasonNotAllowedException {
      _problem = RiderStepProblem.refusalNotAllowed;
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
    return done;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
