import 'package:balance/balance.dart';
import 'package:balance/balance_testing.dart';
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
import 'balance_row.dart';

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
        afterSignOut: () async => push?.signOut(),
      )
    : InMemorySettingsRepository();

/// The customer's refund balance behind one seam, created once at startup
/// (same rule as the addresses): the backend on a configured build, fixtures on
/// a demo one.
BalanceRepository balanceRepository({required bool configured}) => configured
    ? SupabaseBalanceRepository.initialized()
    : InMemoryBalanceRepository();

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
  /// The balance row is drawn only when the composition root supplies both the
  /// seam and the door: a screen test that does not care about money gets the
  /// profile it had before.
  BalanceRepository? balance,
  Future<void> Function()? openBalance,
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
      if (balance != null && openBalance != null)
        BalanceRow(repository: balance, onOpen: openBalance),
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
