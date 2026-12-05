import 'package:shared_preferences/shared_preferences.dart';

import '../domain/rider_access.dart';

/// The device memory of each account's rider role, in app preferences.
class PrefsRiderAccessStore implements RiderAccessStore {
  static String _key(String userId) => 'rider_access.$userId';

  @override
  Future<RiderAccess?> read(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_key(userId));
    return RiderAccess.values.where((v) => v.name == name).firstOrNull;
  }

  @override
  Future<void> write(String userId, RiderAccess access) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(userId), access.name);
  }
}
