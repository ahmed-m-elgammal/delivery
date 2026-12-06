import 'package:core/core.dart';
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
    this.supportBudget = AppDuration.optionalRead,
  });

  final RiderAccountServices services;
  final RiderOrdersRepository _orders;

  /// How long the screen waits for the optional contact read before it paints
  /// what it has. Bounded on purpose: the identity is not made to wait on a
  /// request the screen can live without, and a contact that arrives after the
  /// budget is dropped rather than inserted under a rider who has started
  /// reading.
  final Duration supportBudget;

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
    // both reads start together. Sequential reads made the screen wait for the
    // identity and then, on top of it, for the contacts: the sum of two round
    // trips for one screen.
    final profileRead = services.account.loadProfile();
    final contactsRead = _readContacts();
    try {
      _profile = await profileRead;
      _stale = false;
      // The identity is in hand. Give the contacts the budget, then paint
      // without them: a support row is worth a short wait, never a longer one.
      final contacts = await contactsRead.timeout(
        supportBudget,
        onTimeout: () => null,
      );
      if (contacts != null) {
        _support = contacts.support;
        _linkOpens = contacts.linkOpens;
      }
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

  /// The contacts and the one probe that decides whether the WhatsApp row can
  /// open anything. Never throws: a failed read is "no contacts", which hides
  /// the rows instead of failing the screen.
  Future<({RiderSupport support, bool linkOpens})?> _readContacts() async {
    try {
      final support = await services.account.loadSupport();
      final probe = services.canOpenLink;
      final number = support.whatsapp;
      final opens = probe == null || number == null
          ? true
          : await probe(Uri.https('wa.me', '/$number'));
      return (support: support, linkOpens: opens);
    } on Object {
      return null;
    }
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
