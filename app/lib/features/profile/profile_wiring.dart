import 'package:material_ui/material_ui.dart';
import 'package:notifications/notifications.dart';
import 'package:profile/profile.dart';
import 'package:profile/profile_testing.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';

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
          if (enabled) {
            await push?.enable();
          } else {
            await push?.signOut();
          }
        },
        afterSignOut: () async => push?.signOut(),
      )
    : InMemorySettingsRepository();

/// Saved addresses behind one seam, created once at startup (same rule).
AddressRepository addressRepository({required bool configured}) => configured
    ? SupabaseAddressRepository.initialized()
    : InMemoryAddressRepository();

/// The Profile tab: account, language, notifications, order history,
/// sign out and delete account.
Widget profileTab({
  required SettingsRepository repository,
  required VoidCallback openOrders,
  required VoidCallback openAddresses,
  required VoidCallback onSignedOut,
}) => SettingsScreen(
  repository: repository,
  embedded: true,
  onOrderHistory: openOrders,
  onSavedAddresses: openAddresses,
  onLanguageChanged: (code) => appLocale.value = Locale(code),
  onSignedOut: onSignedOut,
  onAccountDeleted: onSignedOut,
);
