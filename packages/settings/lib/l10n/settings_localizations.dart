import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'settings_localizations_ar.dart';
import 'settings_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of SettingsLocalizations
/// returned by `SettingsLocalizations.of(context)`.
///
/// Applications need to include `SettingsLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/settings_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: SettingsLocalizations.localizationsDelegates,
///   supportedLocales: SettingsLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the SettingsLocalizations.supportedLocales
/// property.
abstract class SettingsLocalizations {
  SettingsLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static SettingsLocalizations of(BuildContext context) {
    return Localizations.of<SettingsLocalizations>(
      context,
      SettingsLocalizations,
    )!;
  }

  static const LocalizationsDelegate<SettingsLocalizations> delegate =
      _SettingsLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// Settings screen title
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Language section header
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageSection;

  /// Language option, written in its own language
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Language option, written in its own language
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// Notifications section header
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsSection;

  /// Notifications switch label: the master switch for every alert this app sends to this phone
  ///
  /// In en, this message translates to:
  /// **'Push notifications'**
  String get notificationsLabel;

  /// Notifications switch helper text: what the switch does, without naming one kind of alert
  ///
  /// In en, this message translates to:
  /// **'Alerts from Marketak on this phone.'**
  String get notificationsHint;

  /// Notifications switch helper text when the phone refuses the permission
  ///
  /// In en, this message translates to:
  /// **'Notifications are off for Marketak in your phone\'s settings. Allow them there and they will arrive.'**
  String get notificationsBlockedHint;

  /// Account section header
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountSection;

  /// Account name when signed in as a guest
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get guestAccount;

  /// Sign out row
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOutLabel;

  /// Sign out dialog title
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutConfirmTitle;

  /// Sign out dialog body
  ///
  /// In en, this message translates to:
  /// **'You can sign back in any time.'**
  String get signOutConfirmBody;

  /// Delete account row
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccountLabel;

  /// Delete dialog title
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteConfirmTitle;

  /// Delete dialog body: what deletion does, with no retention explanation
  ///
  /// In en, this message translates to:
  /// **'Your personal details are removed and this cannot be undone.'**
  String get deleteConfirmBody;

  /// Dialog dismiss button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get confirmCancel;

  /// Snackbar when a settings action fails
  ///
  /// In en, this message translates to:
  /// **'That did not go through. Try again.'**
  String get actionFailed;

  /// Error state message
  ///
  /// In en, this message translates to:
  /// **'Could not load your settings.'**
  String get loadError;

  /// Guest account row action, opens sign-in
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInLabel;

  /// Profile tab title
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// Row that opens the customer orders
  ///
  /// In en, this message translates to:
  /// **'Order history'**
  String get orderHistoryLabel;

  /// Row that opens the saved addresses
  ///
  /// In en, this message translates to:
  /// **'Saved addresses'**
  String get savedAddressesLabel;

  /// Row that opens the profile editor
  ///
  /// In en, this message translates to:
  /// **'Edit name and mobile number'**
  String get editProfileLabel;

  /// Profile editor screen title
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfileTitle;

  /// Name field label in the profile editor
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get profileNameField;

  /// Phone field label in the profile editor
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get profilePhoneField;

  /// Profile editor save button
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get profileSaveAction;

  /// Why the profile save is disabled: no name
  ///
  /// In en, this message translates to:
  /// **'Enter your name.'**
  String get profileNameRequired;

  /// Why the profile save is disabled: no phone
  ///
  /// In en, this message translates to:
  /// **'Enter your mobile number.'**
  String get profilePhoneRequired;

  /// Server refused the name as too long
  ///
  /// In en, this message translates to:
  /// **'That name is longer than we can save.'**
  String get profileNameInvalid;

  /// Server refused the phone number's shape
  ///
  /// In en, this message translates to:
  /// **'Enter a mobile number we can reach you on.'**
  String get profilePhoneInvalid;

  /// Profile editor save failed
  ///
  /// In en, this message translates to:
  /// **'That did not save. Try again.'**
  String get profileSaveFailed;

  /// Profile editor could not read the current values
  ///
  /// In en, this message translates to:
  /// **'We could not load your profile.'**
  String get profileLoadFailed;

  /// Legal section header on Profile and Settings, above the Terms and Privacy rows
  ///
  /// In en, this message translates to:
  /// **'Legal'**
  String get legalSection;

  /// Row that opens the bundled Terms of Service
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get termsLabel;

  /// Row that opens the bundled Privacy Policy
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyLabel;

  /// Order history subtitle when the newest past order was placed today
  ///
  /// In en, this message translates to:
  /// **'Last order: today'**
  String get lastOrderToday;

  /// Order history subtitle when the newest past order was placed yesterday
  ///
  /// In en, this message translates to:
  /// **'Last order: yesterday'**
  String get lastOrderYesterday;

  /// Order history subtitle, two days; Arabic keeps its dual form
  ///
  /// In en, this message translates to:
  /// **'Last order: 2 days ago'**
  String get lastOrderTwoDaysAgo;

  /// Order history subtitle, 3 to 10 days ago
  ///
  /// In en, this message translates to:
  /// **'Last order: {days} days ago'**
  String lastOrderDaysAgo(String days);

  /// Order history subtitle, 11 days or more
  ///
  /// In en, this message translates to:
  /// **'Last order: {days} days ago'**
  String lastOrderManyDaysAgo(String days);

  /// Order history subtitle when the customer has never ordered
  ///
  /// In en, this message translates to:
  /// **'No orders yet'**
  String get lastOrderNone;

  /// App version under the footer links
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String versionLabel(String version);
}

class _SettingsLocalizationsDelegate
    extends LocalizationsDelegate<SettingsLocalizations> {
  const _SettingsLocalizationsDelegate();

  @override
  Future<SettingsLocalizations> load(Locale locale) {
    return SynchronousFuture<SettingsLocalizations>(
      lookupSettingsLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_SettingsLocalizationsDelegate old) => false;
}

SettingsLocalizations lookupSettingsLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return SettingsLocalizationsAr();
    case 'en':
      return SettingsLocalizationsEn();
  }

  throw FlutterError(
    'SettingsLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
