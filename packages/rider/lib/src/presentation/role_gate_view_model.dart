import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import '../domain/rider_access.dart';
import '../data/rider_side_choice.dart';
import '../domain/rider_side.dart';

/// Which home the signed-in account opens.
enum RoleGateDestination { checking, rider, customer }

/// Decides rider home or customer home after sign-in. Anything short of a
/// confirmed approved rider role opens the customer home: a guest, a failed
/// read, a slow network (it gives up after a few seconds). The rider home is never the fallback.
class RoleGateViewModel extends ChangeNotifier {
  RoleGateViewModel({
    required this._access,
    required this._isGuest,
    required this._fresh,
    this._side,
  }) {
    _side?.addListener(_onSideChanged);
  }

  final RiderAccessRepository? _access;
  final bool _isGuest;
  final bool _fresh;

  /// The side this account chose, if it ever chose. A rider who chose the
  /// customer app is an approved rider who opens the customer home, and the
  /// background recheck must not pull them back out of it.
  final RiderSideChoice? _side;

  /// The last answer from the role read. The side choice can only move an
  /// approved rider; a customer's tap cannot reach it, and a stale one cannot
  /// either.
  bool _approved = false;

  RoleGateDestination _destination = RoleGateDestination.checking;
  bool _disposed = false;

  RoleGateDestination get destination => _destination;

  /// The last role answer: true only for a confirmed approved rider.
  bool get isApproved => _approved;

  @override
  void dispose() {
    _disposed = true;
    _side?.removeListener(_onSideChanged);
    super.dispose();
  }

  Future<void> resolve() async {
    final access = _access;
    if (_isGuest || access == null) {
      _set(RoleGateDestination.customer);
      return;
    }
    try {
      final result = await access
          .check(fresh: _fresh)
          .timeout(AppDuration.long * 6);
      _approved = result == RiderAccess.approved;
    } on Object {
      _approved = false;
    }
    await _route();
    // an answer from the device may be old: ask the backend now, in the
    // background, and move the account if the role has changed
    if (!_fresh) unawaited(recheck());
  }

  /// Asks the backend again (at launch behind a remembered answer, and when
  /// the app comes back to the foreground). A customer who has become an
  /// approved rider moves to the rider home. A rider is never moved away
  /// mid-shift: a revoked role only shows as an empty home, and the server
  /// refuses every call. A failed read changes nothing.
  Future<void> recheck() async {
    final access = _access;
    if (_isGuest ||
        access == null ||
        _destination == RoleGateDestination.rider) {
      return;
    }
    try {
      final result = await access
          .check(fresh: true)
          .timeout(AppDuration.long * 6);
      if (result != RiderAccess.approved) return;
      _approved = true;
      // a rider who chose the customer app stays in it: the recheck answers
      // which role they hold, not which side they asked to open
      if (await _side?.load() == RiderSide.customer) return;
      _set(RoleGateDestination.rider);
    } on Object {
      // keep the current home
    }
  }

  /// The approved rider's home, or the customer home when they chose it.
  Future<void> _route() async {
    if (!_approved) {
      _set(RoleGateDestination.customer);
      return;
    }
    final chosen = await _side?.load();
    _set(
      chosen == RiderSide.customer
          ? RoleGateDestination.customer
          : RoleGateDestination.rider,
    );
  }

  /// The choice changed from one of the two rows that switch sides. Moving an
  /// account that is not an approved rider would be a way around the gate.
  void _onSideChanged() {
    switch (_side?.value) {
      case RiderSide.customer:
        _set(RoleGateDestination.customer);
      case RiderSide.rider:
        if (_approved) _set(RoleGateDestination.rider);
      case null:
        break;
    }
  }

  void _set(RoleGateDestination value) {
    if (_disposed) return;
    _destination = value;
    notifyListeners();
  }
}
