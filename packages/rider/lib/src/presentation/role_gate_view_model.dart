import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import '../domain/rider_access.dart';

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
  });

  final RiderAccessRepository? _access;
  final bool _isGuest;
  final bool _fresh;

  RoleGateDestination _destination = RoleGateDestination.checking;
  bool _disposed = false;

  RoleGateDestination get destination => _destination;

  @override
  void dispose() {
    _disposed = true;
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
      _set(
        result == RiderAccess.approved
            ? RoleGateDestination.rider
            : RoleGateDestination.customer,
      );
    } on Object {
      _set(RoleGateDestination.customer);
    }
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
      if (result == RiderAccess.approved) _set(RoleGateDestination.rider);
    } on Object {
      // keep the current home
    }
  }

  void _set(RoleGateDestination value) {
    if (_disposed) return;
    _destination = value;
    notifyListeners();
  }
}
