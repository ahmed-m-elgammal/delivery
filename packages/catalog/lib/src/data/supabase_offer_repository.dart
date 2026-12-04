import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/offer.dart';
import '../domain/offer_repository.dart';
import 'offer_mapper.dart';

/// Reads offer_popups on the app's session (or the guest's anon one). Row
/// level security already hides rows that are off or outside their dates;
/// the filters repeat it so the newest live row is the one returned.
class SupabaseOfferRepository implements OfferRepository {
  const SupabaseOfferRepository(this._client);

  SupabaseOfferRepository.initialized() : _client = Supabase.instance.client;

  final SupabaseClient _client;

  @override
  Future<Offer?> newestLive() async {
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await _client
        .from('offer_popups')
        .select('id, title, body, promo_code')
        .eq('is_active', true)
        .lte('starts_at', now)
        .gt('ends_at', now)
        .order('starts_at', ascending: false)
        .limit(1);
    if (rows.isEmpty) return null;
    return offerFromRow(rows.first);
  }
}
