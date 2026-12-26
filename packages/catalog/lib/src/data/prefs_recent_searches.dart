import 'package:shared_preferences/shared_preferences.dart';

import '../domain/recent_searches.dart';

/// Keeps the customer's last few searches on the device, the way the seen
/// offers are kept: one small list, no account, no server.
class PrefsRecentSearches implements RecentSearches {
  const PrefsRecentSearches();

  static const _key = 'recent_searches';

  @override
  Future<List<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return [...?prefs.getStringList(_key)];
  }

  @override
  Future<List<String>> record(String query) async {
    final word = query.trim();
    if (word.isEmpty) return load();
    final prefs = await SharedPreferences.getInstance();
    final lower = word.toLowerCase();
    final kept = [
      for (final entry in [...?prefs.getStringList(_key)])
        // the same word, or the beginning of the word being typed now: one
        // search, not two
        if (entry.toLowerCase() != lower && !lower.startsWith(entry.toLowerCase()))
          entry,
    ]..insert(0, word);
    final trimmed = kept.take(RecentSearches.keep).toList();
    await prefs.setStringList(_key, trimmed);
    return trimmed;
  }

  @override
  Future<List<String>> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    return const [];
  }
}
