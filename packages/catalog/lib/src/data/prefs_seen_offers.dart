import 'package:shared_preferences/shared_preferences.dart';

import '../domain/seen_offers.dart';

/// Keeps the shown offer ids on the device. Only the last [_keep] are kept,
/// since only the newest live offer is ever asked about.
class PrefsSeenOffers implements SeenOffers {
  static const _key = 'offer_popup_seen';
  static const _keep = 20;

  @override
  Future<bool> hasSeen(String offerId) async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key) ?? const []).contains(offerId);
  }

  @override
  Future<void> markSeen(String offerId) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = [...?prefs.getStringList(_key)];
    if (ids.contains(offerId)) return;
    ids.add(offerId);
    await prefs.setStringList(
      _key,
      ids.length > _keep ? ids.sublist(ids.length - _keep) : ids,
    );
  }
}
