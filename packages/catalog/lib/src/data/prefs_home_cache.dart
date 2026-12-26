import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/home_cache.dart';
import '../domain/home_data.dart';
import 'home_cache_json.dart';

/// Keeps the last home read on the device, the way the seen offers and the last
/// few searches are kept: one small value, no account, no server (idea 11).
class PrefsHomeCache implements HomeCache {
  const PrefsHomeCache();

  static const _key = 'home_cache';

  @override
  Future<CachedHome?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_key);
    if (stored == null || stored.isEmpty) return null;
    final decoded = HomeCacheJson.decode(jsonDecode(stored));
    if (decoded == null) return null;
    return CachedHome(data: decoded.$1, at: decoded.$2, addressLine: decoded.$3);
  }

  @override
  Future<void> write(
    HomeData data,
    DateTime at, {
    String? addressLine,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(HomeCacheJson.encode(data, at, addressLine: addressLine)),
    );
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
