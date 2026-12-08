import 'package:shared_preferences/shared_preferences.dart';

import '../domain/rider_side.dart';

/// The device memory of each account's chosen side, in app preferences. Keyed
/// per account like the rider access memory: one phone can hold a rider's
/// account and a family member's, and one choosing the customer app says
/// nothing about the other.
class PrefsRiderSideStore implements RiderSideStore {
  static String _key(String userId) => 'rider_side.$userId';

  @override
  Future<RiderSide?> read(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_key(userId));
    return RiderSide.values.where((v) => v.name == name).firstOrNull;
  }

  @override
  Future<void> write(String userId, RiderSide side) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(userId), side.name);
  }
}
