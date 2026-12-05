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
/// rider home, which is what they had before this existed.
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
  bool _loaded = false;

  /// The side this account chose, or null when it never chose.
  @override
  RiderSide? get value => _value;

  /// Reads the saved choice for the signed-in account. Once per session: the
  /// gate asks at every launch and every resume, and the answer cannot change
  /// without going through [choose]. A failed read leaves the choice unset,
  /// which is the old behaviour, not an error the gate has to handle.
  Future<RiderSide?> load() async {
    if (_loaded) return _value;
    final user = _account();
    if (user == null) return null;
    try {
      _value = await _store.read(user);
    } on Object {
      _value = null;
    }
    _loaded = true;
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
    _value = side;
    _loaded = true;
    notifyListeners();
    final user = _account();
    if (user == null) return;
    try {
      await _store.write(user, side);
    } on Object {
      // the choice stands for this session
    }
  }
}
