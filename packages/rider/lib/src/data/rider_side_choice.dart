import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_side.dart';
import 'prefs_rider_side_store.dart';

/// The side the signed-in account chose, kept on the device and read once.
///
/// One instance at the composition root, like the rider access repository: the
/// role gate reads it before it routes, and the two rows that switch sides
/// write it. Listeners are told when the choice changes so the gate can put the
/// other home in place without a relaunch.
///
/// Null means the account never chose, and an approved rider then opens the
/// customer home like anyone else: the rider side is reached by choosing it,
/// and a fresh sign-in always starts on the customer home.
class RiderSideChoice extends ChangeNotifier
    implements ValueListenable<RiderSide?> {
  RiderSideChoice({required this._store, required this._userId});

  /// The real thing: the account's choice in app preferences.
  factory RiderSideChoice.initialized() => RiderSideChoice(
    store: PrefsRiderSideStore(),
    userId: () => Supabase.instance.client.auth.currentUser?.id,
  );

  final RiderSideStore _store;
  final String? Function() _userId;

  RiderSide? _value;

  /// The account [_value] was read for. One phone can hold a rider's account
  /// and a family member's, so a cached side belongs to an account, not to the
  /// session: the next account to sign in reads its own choice instead of
  /// inheriting the one before it.
  String? _loadedFor;

  /// The side this account chose, or null when it never chose.
  @override
  RiderSide? get value => _value;

  /// Reads the saved choice for the signed-in account. Once per account: the
  /// gate asks at every launch and every resume, and the answer cannot change
  /// without going through [choose]. A failed read leaves the choice unset,
  /// which is the old behaviour, not an error the gate has to handle.
  ///
  /// The account is re-checked on every call, and a different account is read
  /// fresh. Signed out there is nothing to key a choice on, and the answer is
  /// null.
  Future<RiderSide?> load() async {
    final user = _account();
    if (user == null) {
      _value = null;
      _loadedFor = null;
      return null;
    }
    if (_loadedFor == user) return _value;
    try {
      _value = await _store.read(user);
    } on Object {
      _value = null;
    }
    _loadedFor = user;
    return _value;
  }

  /// The signed-in account, or null when there is none to key the choice on
  /// (a demo build, a test, a build with no client up).
  String? _account() {
    try {
      return _userId();
    } on Object {
      return null;
    }
  }

  /// Records the choice for this account and tells the gate. A failed write
  /// still moves this session, and the next launch falls back to the rider
  /// home; losing the tap would be worse than losing its memory.
  Future<void> choose(RiderSide side) async {
    final user = _account();
    _value = side;
    _loadedFor = user;
    notifyListeners();
    if (user == null) return;
    try {
      await _store.write(user, side);
    } on Object {
      // the choice stands for this session
    }
  }
}
