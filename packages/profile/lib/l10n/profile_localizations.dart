import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'profile_localizations_ar.dart';
import 'profile_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of ProfileLocalizations
/// returned by `ProfileLocalizations.of(context)`.
///
/// Applications need to include `ProfileLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/profile_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: ProfileLocalizations.localizationsDelegates,
///   supportedLocales: ProfileLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the ProfileLocalizations.supportedLocales
/// property.
abstract class ProfileLocalizations {
  ProfileLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static ProfileLocalizations of(BuildContext context) {
    return Localizations.of<ProfileLocalizations>(
      context,
      ProfileLocalizations,
    )!;
  }

  static const LocalizationsDelegate<ProfileLocalizations> delegate =
      _ProfileLocalizationsDelegate();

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

  /// Saved addresses screen title
  ///
  /// In en, this message translates to:
  /// **'Saved addresses'**
  String get addressesTitle;

  /// Empty state title
  ///
  /// In en, this message translates to:
  /// **'No saved addresses yet'**
  String get addressesEmptyTitle;

  /// Empty state hint
  ///
  /// In en, this message translates to:
  /// **'You add an address the first time you check out.'**
  String get addressesEmptyHint;

  /// Title of an address that has no label
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get addressNoLabel;

  /// Badge on the address used for orders
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultBadge;

  /// Action that makes an address the default
  ///
  /// In en, this message translates to:
  /// **'Use for orders'**
  String get makeDefault;

  /// Action that deletes an address
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteAddress;

  /// Delete dialog title
  ///
  /// In en, this message translates to:
  /// **'Delete this address?'**
  String get deleteTitle;

  /// Delete dialog body
  ///
  /// In en, this message translates to:
  /// **'Past orders keep their delivery address.'**
  String get deleteBody;

  /// Dialog cancel
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Load failure
  ///
  /// In en, this message translates to:
  /// **'We could not load your addresses.'**
  String get loadError;

  /// Write failure snackbar
  ///
  /// In en, this message translates to:
  /// **'That did not go through. Try again.'**
  String get actionFailed;

  /// A saved-address write was refused because the session ended.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to change your addresses.'**
  String get addressWriteSignIn;

  /// A default address write lost a race with another phone (addresses_one_default, 0037).
  ///
  /// In en, this message translates to:
  /// **'Another address became the default at the same moment. Try again.'**
  String get addressWriteConflict;

  /// The database refused the write on a row rule (0086 addresses_line_is_an_address), so the row cannot be updated until it is repaired.
  ///
  /// In en, this message translates to:
  /// **'One of your saved addresses can\'t be changed right now, so this didn\'t go through. Contact support and we\'ll sort it out.'**
  String get addressWriteBlocked;

  /// The delete went through and the default step behind it did not, so the line says which half happened.
  ///
  /// In en, this message translates to:
  /// **'The address was deleted, but we couldn\'t pick a new default. Choose one yourself.'**
  String get addressWriteDefaultAfterDelete;

  /// The delete landed and the session ended before a new default was picked.
  ///
  /// In en, this message translates to:
  /// **'The address was deleted. Sign in again to choose a new default.'**
  String get addressWriteDeleteSignedOut;
}

class _ProfileLocalizationsDelegate
    extends LocalizationsDelegate<ProfileLocalizations> {
  const _ProfileLocalizationsDelegate();

  @override
  Future<ProfileLocalizations> load(Locale locale) {
    return SynchronousFuture<ProfileLocalizations>(
      lookupProfileLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_ProfileLocalizationsDelegate old) => false;
}

ProfileLocalizations lookupProfileLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return ProfileLocalizationsAr();
    case 'en':
      return ProfileLocalizationsEn();
  }

  throw FlutterError(
    'ProfileLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
