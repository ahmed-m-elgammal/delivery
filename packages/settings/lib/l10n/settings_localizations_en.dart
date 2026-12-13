// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'settings_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class SettingsLocalizationsEn extends SettingsLocalizations {
  SettingsLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settingsTitle => 'Settings';

  @override
  String get languageSection => 'Language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get notificationsSection => 'Notifications';

  @override
  String get notificationsLabel => 'Order updates';

  @override
  String get notificationsHint =>
      'Get a notification when your order status changes';

  @override
  String get notificationsBlockedHint =>
      'Notifications are off for Marketak in your phone\'s settings. Allow them there and order updates will arrive.';

  @override
  String get accountSection => 'Account';

  @override
  String get guestAccount => 'Guest';

  @override
  String get signOutLabel => 'Sign out';

  @override
  String get signOutConfirmTitle => 'Sign out?';

  @override
  String get signOutConfirmBody => 'You can sign back in any time.';

  @override
  String get deleteAccountLabel => 'Delete account';

  @override
  String get deleteConfirmTitle => 'Delete your account?';

  @override
  String get deleteConfirmBody =>
      'Your personal details are removed and this cannot be undone.';

  @override
  String get confirmCancel => 'Cancel';

  @override
  String get actionFailed => 'Something went wrong. Try again.';

  @override
  String get loadError => 'Could not load your settings.';

  @override
  String get signInLabel => 'Sign in';

  @override
  String get profileTitle => 'Profile';

  @override
  String get orderHistoryLabel => 'Order history';

  @override
  String get savedAddressesLabel => 'Saved addresses';

  @override
  String get editProfileLabel => 'Edit name and mobile number';

  @override
  String get editProfileTitle => 'Edit profile';

  @override
  String get profileNameField => 'Your name';

  @override
  String get profilePhoneField => 'Mobile number';

  @override
  String get profileSaveAction => 'Save';

  @override
  String get profileNameRequired => 'Enter your name.';

  @override
  String get profilePhoneRequired => 'Enter your mobile number.';

  @override
  String get profileNameInvalid => 'That name is longer than we can save.';

  @override
  String get profilePhoneInvalid =>
      'Enter a mobile number we can reach you on.';

  @override
  String get profileSaveFailed => 'That did not save. Try again.';

  @override
  String get profileLoadFailed => 'We could not load your profile.';

  @override
  String get legalSection => 'Legal';

  @override
  String get termsLabel => 'Terms of Service';

  @override
  String get privacyLabel => 'Privacy Policy';

  @override
  String get lastOrderToday => 'Last order: today';

  @override
  String get lastOrderYesterday => 'Last order: yesterday';

  @override
  String get lastOrderTwoDaysAgo => 'Last order: 2 days ago';

  @override
  String lastOrderDaysAgo(String days) {
    return 'Last order: $days days ago';
  }

  @override
  String lastOrderManyDaysAgo(String days) {
    return 'Last order: $days days ago';
  }

  @override
  String get lastOrderNone => 'No orders yet';

  @override
  String versionLabel(String version) {
    return 'Version $version';
  }
}
