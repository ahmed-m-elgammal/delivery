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
/// read, a slow network (it gives up after a few seconds). The rider home is
/// never the fallback, and it is never the landing either: a fresh sign-in
/// opens the customer home for everyone, rider account included, and the side
/// row in the profile is the only way across.
class RoleGateViewModel extends ChangeNotifier {
  RoleGateViewModel({
    required this._access,
    required this._isGuest,
    required this._fresh,
    this._side,
    this._roleUpdates,
  }) {
    _side?.addListener(_onSideChanged);
    _roleUpdates?.addListener(_onRoleUpdate);
  }

  final RiderAccessRepository? _access;
  final bool _isGuest;
  final bool _fresh;

  /// The side this account chose, if it ever chose. Only an approved rider who
  /// chose the rider side opens the rider home, and only on a session that is
  /// already open: a fresh sign-in starts on the customer home whatever the
  /// device remembers.
  final RiderSideChoice? _side;

  /// The role answer as the rest of the app learns it. The gate resolves once
  /// and then holds that answer, which is right for a launch and wrong for a
  /// code redeemed while the app is open: the profile's row appears and the tap
  /// behind it is refused. Whoever learns the new answer tells this notifier.
  final ValueListenable<bool>? _roleUpdates;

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
    _roleUpdates?.removeListener(_onRoleUpdate);
    super.dispose();
  }

  /// A role answer that arrived after the gate resolved. The home does not
  /// move: the customer side can now offer the rider row, and the row's tap can
  /// cross, which is what the recheck on resume already did one frame too late.
  ///
  /// A guest and a build with no role source are ignored outright. Neither has a
  /// role to update, and a guest must never reach the rider home whatever a
  /// notifier says.
  ///
  /// Only a yes is taken, and that one-way latch is deliberate, not an
  /// oversight. Sign-out clears this notifier (clearRiderRole in rider_wiring)
  /// and every resolve writes the account's real answer into it through
  /// onResolved, so it is not expected to arrive here stale. The value check is
  /// kept as a guard rather than as a design assumption: onResolved can deliver
  /// a false from a notifier that was true when this gate was built, and taking
  /// that false would latch an approval for an account that is not a rider.
  ///
  /// The cost of the one-way latch, stated plainly: a rider whose role is
  /// revoked while the app is open is not moved off the rider home by this path.
  /// They are not left guessing either. The rider home polls every thirty
  /// seconds, the server answers not_a_rider, and the home renders
  /// RiderNotARiderState: "Your rider access is off", a reason, and one action,
  /// Contact support or Sign out depending on whether a support number is
  /// configured (rider_home_screen.dart:196). Whether the app should also move
  /// them on its own is the product question this change leaves alone.
  void _onRoleUpdate() {
    if (_isGuest || _access == null) return;
    if (_roleUpdates?.value != true || _approved) return;
    _approved = true;
    _notify();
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
  /// the app comes back to the foreground), so an account approved since the
  /// device last looked can be offered the rider side. It never moves the
  /// account to the rider home, which is reached only through the side row.
  ///
  /// The role is read again only while the account is not a confirmed rider: for
  /// one that is, the answer cannot change anything on this screen, so it is not
  /// asked for. A revoked rider is therefore not moved off the rider home here;
  /// what they get instead is the rider home's own refusal state, because every
  /// rider call answers not_a_rider and the home polls for it
  /// (RiderNotARiderState, rider_home_screen.dart:196). A failed read changes
  /// nothing.
  Future<void> recheck() async {
    final access = _access;
    if (_isGuest || access == null || _approved) return;
    try {
      final result = await access
          .check(fresh: true)
          .timeout(AppDuration.long * 6);
      if (result != RiderAccess.approved) return;
      _approved = true;
      // the home does not move: the customer side can now offer the rider row
      _notify();
    } on Object {
      // keep the current home
    }
  }

  /// The rider home only for an approved rider who chose it on this session.
  ///
  /// A fresh sign-in lands on the customer home for everyone, rider account
  /// included: the side row in the profile is the only way across. A rider side
  /// kept from an earlier session is forgotten here, so signing out and back in
  /// cannot put the account on the rider home behind the sign-in. A restored
  /// session keeps the side it was on, which is what a rider mid-shift wants
  /// when the app is reopened.
  Future<void> _route() async {
    if (!_approved) {
      _set(RoleGateDestination.customer);
      return;
    }
    final chosen = await _side?.load();
    // Erased on purpose, not tidied away: the model is that a rider account
    // signs in as a customer every time and reaches the rider side only through
    // the row, so the remembered side cannot outlive the sign-in it belonged
    // to. Leaving it would let a relaunch behind this sign-in open the rider
    // home without the row ever being tapped.
    if (chosen == RiderSide.rider && _fresh) {
      await _side?.choose(RiderSide.customer);
    }
    _set(
      chosen == RiderSide.rider && !_fresh
          ? RoleGateDestination.rider
          : RoleGateDestination.customer,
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

  /// Tells the listeners something other than the destination changed (the
  /// role answer), without moving the home.
  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }
}
