import 'package:material_ui/material_ui.dart';
import 'package:notifications/notifications.dart';
import 'package:rider/rider.dart';
import 'package:settings/settings.dart';
import 'package:url_launcher/url_launcher.dart';

import '../profile/profile_wiring.dart';
import 'rider_wiring.dart';

/// The rider's account screens (profile, online pill), wired to the backend.
///
/// Null on a build without a backend (no [riderOrders]): the home then has no
/// pill and keeps its sign out button, so no control is shown that cannot work.
RiderAccountServices? riderAccountServices(SettingsRepository settings) {
  if (riderOrders == null) return null;
  final cached = _cached;
  if (cached != null && identical(_cachedFor, settings)) return cached;
  final dial = riderOpenLink;
  final services = RiderAccountServices(
    account: riderAccountOverride ?? SupabaseRiderAccount.initialized(),
    // the shift is the presence control's state (0180), so it rides the same
    // seam the pill reads. Lazy: SupabaseRiderShift.initialized() touches
    // Supabase.instance, and a widget test that builds the app has no
    // instance, so the client is built on the first read, not here.
    shifts: riderShiftOverride ?? const _LazyRiderShift(),
    // the device preference first, the profile best effort, then the app
    onLanguageSelected: riderLanguageSelected(settings, appLocale),
    onCall: dial == null
        ? null
        : (phone) => dial(Uri(scheme: 'tel', path: phone)),
    onOpenLink: (link) => launchUrl(link, mode: LaunchMode.externalApplication),
    canOpenLink: (link) async {
      try {
        return await canLaunchUrl(link);
      } on Exception {
        return false;
      }
    },
    notifications: _SettingsRiderNotifications(settings, riderPush),
    // no version source is wired (no package_info_plus), so the line is hidden
  );
  _cached = services;
  _cachedFor = settings;
  return services;
}

/// The rider's notification switch, on the same setting the customer's switch
/// writes: one answer on this phone, and the ask is the same system prompt.
class _SettingsRiderNotifications implements RiderNotifications {
  const _SettingsRiderNotifications(this._settings, this._push);

  final SettingsRepository _settings;
  final PushService? _push;

  @override
  Future<bool> enabled() async {
    try {
      return (await _settings.fetchSettings()).notificationsEnabled;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> setEnabled({required bool enabled}) async {
    try {
      return await _settings.setNotificationsEnabled(enabled: enabled);
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> blocked() async {
    try {
      return await _push?.permission() == PushPermission.denied;
    } on Object {
      return false;
    }
  }
}

/// The rider's language choice: the device preference first, the profile best
/// effort, then the app locale. Takes the locale notifier so a test can hand
/// in its own.
@visibleForTesting
Future<void> Function(String code) riderLanguageSelected(
  SettingsRepository settings,
  ValueNotifier<Locale?> locale,
) => (code) async {
  await settings.setLanguage(code);
  locale.value = Locale(code);
};

/// A test hands in its own account instead of the real backend client, which
/// needs `Supabase.initialize`. Production never sets it.
RiderAccountRepository? riderAccountOverride;

/// The same seam for the shift: a widget test with no Supabase instance hands
/// in its own, and production leaves it null and gets the real client on the
/// first read.
RiderShiftRepository? riderShiftOverride;

/// The real shift client, built when it is first read rather than when the
/// services are built, so a build with no Supabase instance does not throw
/// before anything asked for a shift.
class _LazyRiderShift implements RiderShiftRepository {
  const _LazyRiderShift();

  static RiderShiftRepository? _real;

  RiderShiftRepository get _delegate =>
      _real ??= SupabaseRiderShift.initialized();

  @override
  Future<RiderShift> load() => _delegate.load();

  @override
  Future<RiderShift> start() => _delegate.start();

  @override
  Future<RiderShift> end() => _delegate.end();
}

/// Forgets the services built for the last settings repository.
void resetRiderAccountServices() {
  _cached = null;
  _cachedFor = null;
  _LazyRiderShift._real = null;
}

/// Built once per settings repository, not on every build of the role gate.
RiderAccountServices? _cached;
SettingsRepository? _cachedFor;
