import 'dart:async';

import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notifications/notifications.dart';
import 'package:profile/profile.dart';
import 'package:location/location.dart';
import 'package:profile/profile_testing.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';

import '../rider/rider_mode_row.dart';
import '../rider/rider_request_row.dart';
import '../rider/rider_wiring.dart';
import 'app_version.dart';

/// The app language the customer picked. Null follows the device. The app
/// root listens, so a change in Settings switches every screen at once.
final appLocale = ValueNotifier<Locale?>(null);

/// Reads the language saved on this device, once, before the first frame.
Future<void> loadSavedLanguage() async {
  final code = await SupabaseSettingsRepository.savedLanguage();
  if (code != null) appLocale.value = Locale(code);
}

/// The settings seam, created once at startup (same B12 rule as the cart):
/// the backend on a configured build, a fixture on a demo one.
SettingsRepository settingsRepository({
  required bool configured,
  required PushService? push,
  HomeCache homeCache = const PrefsHomeCache(),
}) => configured
    ? SupabaseSettingsRepository.initialized(
        applyNotifications: ({required enabled}) async {
          if (!enabled) {
            await push?.signOut();
            return false;
          }
          // asks the phone: the system prompt the first time, nothing once it
          // has been refused, so the switch only turns on when it really can
          final result = await push?.enable();
          return result == PushPermission.granted;
        },
        readNotifications: () async =>
            await push?.permission() == PushPermission.granted,
        afterSignOut: () async {
          _clearHomeCache(homeCache);
          await push?.signOut();
        },
      )
    : InMemorySettingsRepository(
        afterSignOut: () async => _clearHomeCache(homeCache),
      );

/// Forget the phone-only home snapshot without making a session transition wait
/// on storage. A failed clear must not hold navigation either.
void _clearHomeCache(HomeCache cache) {
  try {
    unawaited(cache.clear().catchError((Object _) {}));
  } on Object {
    // A synchronous storage failure is best effort too.
  }
}

/// Saved addresses behind one seam, created once at startup (same rule).
AddressRepository addressRepository({required bool configured}) => configured
    ? SupabaseAddressRepository.initialized()
    : InMemoryAddressRepository();

/// The customer's default saved address line, the one an order goes to; null
/// when there is none or it cannot be read in a few seconds.
Future<String?> defaultAddressLine(AddressRepository repository) async {
  try {
    final saved = await repository.fetch().timeout(AppDuration.long * 6);
    return saved.isEmpty ? null : saved.first.line;
  } on Object {
    return null;
  }
}

/// The point of that same default address, for the vendor map's distances.
///
/// Null when there is no address, when the address has no point (0175 allows
/// one), or when the read does not come back: the map then shows no distance
/// rather than measuring from zero.
Future<LocationFix?> defaultAddressPoint(AddressRepository repository) async {
  try {
    final saved = await repository.fetch().timeout(AppDuration.long * 6);
    if (saved.isEmpty) return null;
    final address = saved.first;
    if (!address.hasPoint) return null;
    return LocationFix(
      latitude: address.latitude!,
      longitude: address.longitude!,
    );
  } on Object {
    return null;
  }
}

/// The Profile tab: account, name and phone editing, language, notifications,
/// order history, terms and privacy, sign out and delete account.
///
/// [lastOrder] is the customer's newest past order, read by the composition
/// root ([LastOrderDate]) and shown as the Order history subtitle; null draws
/// the row without one.
Widget profileTab({
  required SettingsRepository repository,
  required VoidCallback openOrders,
  LastOrderInfo? lastOrder,
  required VoidCallback openAddresses,
  required Future<bool?> Function() openProfileEditor,
  required VoidCallback openTerms,
  required VoidCallback openPrivacy,
  required VoidCallback onSignedOut,
  /// Whether the Account section draws the become-a-rider row at all
  /// ([riderSelfSignup], read from the dashboard setting at startup).
  required bool riderSelfSignup,
  String version = appVersion,
}) => ValueListenableBuilder<bool>(
  valueListenable: riderApproved,
  builder: (context, approved, _) => SettingsScreen(
    repository: repository,
    embedded: true,
    onOrderHistory: openOrders,
    lastOrder: lastOrder,
    appVersion: version,
    onSavedAddresses: openAddresses,
    onEditProfile: openProfileEditor,
    onOpenTerms: openTerms,
    onOpenPrivacy: openPrivacy,
    onLanguageChanged: (code) => appLocale.value = Locale(code),
    onSignedOut: onSignedOut,
    onAccountDeleted: onSignedOut,
    extraAccountRows: [
      if (approved)
        const RiderModeRow()
      else if (riderRequests != null && riderSelfSignup)
        RiderRequestRow(
          onAddPhone: () async {
            await openProfileEditor();
          },
        ),
    ],
  ),
);

/// The language this phone is showing, ar or en, for the push token: an
/// announcement reaches it in the language it reads (0338).
String pushLocaleCode() {
  final locale =
      appLocale.value ?? WidgetsBinding.instance.platformDispatcher.locale;
  return locale.languageCode == 'en' ? 'en' : 'ar';
}
