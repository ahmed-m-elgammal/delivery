import 'package:flutter/foundation.dart';

import '../domain/rider_account.dart';
import '../domain/rider_order.dart';

enum RiderProfileStatus { loading, ready, error }

/// The profile screen: the rider's own row. Read once on open, not on the
/// home's timer. A failed refresh over data keeps the data and marks it stale.
class RiderProfileViewModel extends ChangeNotifier {
  RiderProfileViewModel({
    required this.services,
    required this._orders,
  });

  final RiderAccountServices services;
  final RiderOrdersRepository _orders;

  RiderProfileStatus _status = RiderProfileStatus.loading;
  RiderProfile? _profile;
  bool _stale = false;
  RiderSupport? _support;
  bool _linkOpens = true;
  bool? _unfinished;
  bool _hidden = false;
  bool _disposed = false;

  RiderProfileStatus get status => _status;
  RiderProfile? get profile => _profile;

  /// The contacts the dashboard configures, or none when they cannot be read.
  RiderSupport get support => _support ?? services.support;
  bool get canCall => support.phone != null && services.onCall != null;
  bool get canWhatsapp =>
      support.whatsapp != null && services.onOpenLink != null && _linkOpens;
  bool get stale => _stale;

  /// Last known answer to "does this rider have an unfinished order".
  bool? get unfinished => _unfinished;

  /// The server says unfinished while the list shows no order (a held part, a
  /// vendor's own rider, a revoked role): the screen must explain it.
  bool get unfinishedIsHidden => _hidden;

  Future<void> load() async {
    try {
      _profile = await services.account.loadProfile();
      _stale = false;
      // the contacts and the link probe come in before the screen is called
      // ready, so the support rows never pop in under a profile already read
      await _loadSupport();
      _status = RiderProfileStatus.ready;
    } on Object {
      if (_profile == null) {
        _status = RiderProfileStatus.error;
      } else {
        _stale = true;
      }
    }
    _notify();
  }

  Future<void> _loadSupport() async {
    try {
      _support = await services.account.loadSupport();
      final probe = services.canOpenLink;
      final number = _support?.whatsapp;
      if (probe != null && number != null) {
        _linkOpens = await probe(Uri.https('wa.me', '/$number'));
      }
    } on Object {
      // no contacts: the buttons stay hidden
    }
    _notify();
  }

  Future<void> retry() {
    _status = RiderProfileStatus.loading;
    _notify();
    return load();
  }

  /// Reads the open orders again and answers the one "unfinished" question
  /// ([RiderOrdersSnapshot.unfinished]). When the read fails the last answer
  /// stands. Null (not known) lets the rider through to the log-out dialog:
  /// log out is a client-only rule and an unknown is not a block.
  Future<bool?> hasUnfinished() async {
    try {
      final snapshot = await _orders.load();
      _unfinished = snapshot.unfinished;
      _hidden = snapshot.hasActivePart == true && snapshot.orders.isEmpty;
    } on Object {
      // keep the last known answer
    }
    return _unfinished;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
