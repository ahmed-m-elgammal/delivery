import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_account.dart';

/// The rider's account on the real backend: reads on the rider's own rows,
/// writes only through `set_rider_online` and `request_my_account_deletion`
/// (0090).
class SupabaseRiderAccount implements RiderAccountRepository {
  SupabaseRiderAccount(this._client);

  factory SupabaseRiderAccount.initialized() =>
      SupabaseRiderAccount(Supabase.instance.client);

  final SupabaseClient _client;

  String get _uid {
    final user = _client.auth.currentUser;
    if (user == null) throw const RiderRefusal(RiderRefusalCode.notARider);
    return user.id;
  }

  @override
  Future<RiderProfile> loadProfile() async {
    final row = await _client
        .from('users')
        .select('display_name, phone, deletion_requested_at')
        .eq('id', _uid)
        .maybeSingle();
    final at = row?['deletion_requested_at'] as String?;
    return RiderProfile(
      name: row?['display_name'] as String?,
      phone: row?['phone'] as String?,
      deletionRequestedAt: at == null ? null : DateTime.tryParse(at),
    );
  }

  @override
  Future<bool?> isOnline() async {
    final row = await _client
        .from('riders')
        .select('is_online')
        .eq('user_id', _uid)
        .maybeSingle();
    if (row == null) return null;
    return row['is_online'] == true;
  }

  @override
  Future<bool> setOnline({required bool online}) async {
    try {
      final result = await _client.rpc<dynamic>(
        'set_rider_online',
        params: {'p_online': online},
      );
      return result == true;
    } on PostgrestException catch (e) {
      throw riderRefusalFromError(e) ?? e;
    }
  }

  @override
  Future<DateTime> requestDeletion() async {
    try {
      final result = await _client.rpc<dynamic>('request_my_account_deletion');
      return DateTime.parse(result as String);
    } on PostgrestException catch (e) {
      throw riderRefusalFromError(e) ?? e;
    }
  }

  @override
  Future<RiderSupport> loadSupport() async {
    final rows = await _client
        .from('settings')
        .select('key, value')
        .inFilter('key', ['help_whatsapp_number']);
    // One configured number, two ways to reach it: the WhatsApp row opens a
    // chat and the settle line on the Done tab dials it. Leaving `phone` empty
    // made the settle line impossible to reach, in either direction.
    String? number;
    for (final row in (rows as List).cast<Map<String, dynamic>>()) {
      final v = row['value'];
      if (row['key'] == 'help_whatsapp_number' && v is String) {
        final digits = v.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.isNotEmpty) number = digits;
      }
    }
    return RiderSupport(phone: number, whatsapp: number);
  }
}

/// The refusal a `rider:<code>` server error stands for, or null for any other
/// error. Public so it can be tested without a client.
@visibleForTesting
RiderRefusal? riderRefusalFromError(PostgrestException e) {
  const codes = {
    'rider:active_part': RiderRefusalCode.activePart,
    'rider:cash_unsettled': RiderRefusalCode.cashUnsettled,
    'rider:no_rider_row': RiderRefusalCode.noRiderRow,
    'rider:not_a_rider': RiderRefusalCode.notARider,
  };
  for (final entry in codes.entries) {
    if (e.message.contains(entry.key)) return RiderRefusal(entry.value);
  }
  return null;
}
