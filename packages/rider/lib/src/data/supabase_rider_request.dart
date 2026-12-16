import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_request.dart';

/// The account's own driver-mode row on the real backend: its `user_roles` row
/// and its phone read back, and the two writes, `request_rider_role` and
/// `cancel_rider_request` (0178).
///
/// The reads name the signed-in user on purpose. `user_roles_read` lets an admin
/// read every row (0017:79), so without the filter an admin signed in to the app
/// would read whichever rider row came first instead of their own, and a
/// customer would be told they were approved.
class SupabaseRiderRequest implements RiderRequestRepository, RiderCodeRedeemer {
  SupabaseRiderRequest(this._client);

  factory SupabaseRiderRequest.initialized() =>
      SupabaseRiderRequest(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<RiderRequestSnapshot> read() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      return const RiderRequestSnapshot(state: RiderRequestState.none);
    }
    final role = await _client
        .from('user_roles')
        .select('status, requested_at, decided_at, request_generation')
        .eq('user_id', user.id)
        .eq('role', 'rider')
        .maybeSingle();
    final profile = await _client
        .from('users')
        .select('phone')
        .eq('id', user.id)
        .maybeSingle();
    return RiderRequestSnapshot(
      state: riderRequestStateOf(role?['status'] as String?),
      phone: profile?['phone'] as String?,
      requestedAt: riderRequestTimeOf(role?['requested_at']),
      decidedAt: riderRequestTimeOf(role?['decided_at']),
      generation: role?['request_generation'] as String?,
    );
  }

  /// The Account row's read: the status column and nothing else.
  @override
  Future<RiderRequestState> readRole() async {
    final user = _client.auth.currentUser;
    if (user == null) return RiderRequestState.none;
    final role = await _client
        .from('user_roles')
        .select('status')
        .eq('user_id', user.id)
        .eq('role', 'rider')
        .maybeSingle();
    return riderRequestStateOf(role?['status'] as String?);
  }

  @override
  Future<RiderRequestState> request() async {
    try {
      final answer = await _client.rpc<dynamic>('request_rider_role');
      return riderRequestStateOf(answer as String?);
    } on PostgrestException catch (e) {
      throw riderRequestRefusalFromError(e) ?? e;
    }
  }

  @override
  Future<void> cancel({required String generation}) async {
    try {
      await _client.rpc<dynamic>('cancel_rider_request',
          params: {'p_expected_generation': generation});
    } on PostgrestException catch (e) {
      throw riderRequestRefusalFromError(e) ?? e;
    }
  }

  /// Redeems a single-use access code (0204). The server normalises it, so the
  /// dashes and spaces a person types are its business, not this client's.
  @override
  Future<RiderRequestState> redeem(String code) async {
    try {
      final answer = await _client.rpc<dynamic>(
          'redeem_role_code', params: {'p_code': code});
      return riderRequestStateOf(answer as String?);
    } on PostgrestException catch (e) {
      throw riderRequestRefusalFromError(e) ?? e;
    }
  }
}

/// The state a `user_roles.status` value stands for. Anything unknown (no row,
/// a status this build does not know) is [RiderRequestState.none]: the screen
/// then offers the request, and the server decides whether it may be made.
@visibleForTesting
RiderRequestState riderRequestStateOf(String? status) => switch (status) {
  'requested' => RiderRequestState.requested,
  'rejected' => RiderRequestState.rejected,
  'revoked' => RiderRequestState.revoked,
  'approved' => RiderRequestState.approved,
  _ => RiderRequestState.none,
};

/// A `timestamptz` from the row as a local moment; null when the column is
/// null or holds something this build cannot read.
@visibleForTesting
DateTime? riderRequestTimeOf(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}

/// The refusal a `rider:<code>` server error stands for, or null for any other
/// error. Public so it can be tested without a client.
@visibleForTesting
RiderRequestRefusal? riderRequestRefusalFromError(PostgrestException e) {
  const codes = {
    'rider:not_signed_in': RiderRequestRefusalCode.notSignedIn,
    'rider:no_phone': RiderRequestRefusalCode.noPhone,
    'rider:already_a_rider': RiderRequestRefusalCode.alreadyARider,
    'rider:no_request': RiderRequestRefusalCode.noRequest,
    'rider:request_changed': RiderRequestRefusalCode.requestChanged,
    'rider:not_eligible': RiderRequestRefusalCode.notEligible,
    'rider:request_cooldown': RiderRequestRefusalCode.requestCooldown,
    // 0204's code path answers with the same '<prefix>:<code>' shape
    'role:not_signed_in': RiderRequestRefusalCode.notSignedIn,
    'role:already_a_rider': RiderRequestRefusalCode.alreadyARider,
    'role:not_eligible': RiderRequestRefusalCode.notEligible,
    'role:request_rejected': RiderRequestRefusalCode.requestRejected,
    'role:code_unusable': RiderRequestRefusalCode.codeUnusable,
  };
  for (final entry in codes.entries) {
    if (e.message.contains(entry.key)) return RiderRequestRefusal(entry.value);
  }
  return null;
}
