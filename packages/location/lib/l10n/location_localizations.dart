import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'location_localizations_ar.dart';
import 'location_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of LocationLocalizations
/// returned by `LocationLocalizations.of(context)`.
///
/// Applications need to include `LocationLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/location_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: LocationLocalizations.localizationsDelegates,
///   supportedLocales: LocationLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the LocationLocalizations.supportedLocales
/// property.
abstract class LocationLocalizations {
  LocationLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static LocationLocalizations of(BuildContext context) {
    return Localizations.of<LocationLocalizations>(
      context,
      LocationLocalizations,
    )!;
  }

  static const LocalizationsDelegate<LocationLocalizations> delegate =
      _LocationLocalizationsDelegate();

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

  /// The Open Database License credit drawn in the map's corner. A licence notice, not UI copy: the © and the OpenStreetMap name stay as they are, in Latin script, in every language.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap contributors'**
  String get mapAttribution;

  /// Shown in place of the map when it cannot be drawn: the archive did not open, the style did not read, or every tile of the first screen failed. Short, and never a raw error.
  ///
  /// In en, this message translates to:
  /// **'The map didn\'t load.'**
  String get mapFailed;

  /// The second line under mapFailed: why it happened, in one sentence, without naming which of the three reads failed (the customer cannot act on that difference and it would be a raw error by another name). The ways to set the point anyway are on the screen's own buttons, not in this sentence.
  ///
  /// In en, this message translates to:
  /// **'That\'s usually a connection problem.'**
  String get mapFailedDetail;

  /// The button under mapFailed. It re-opens the archive and re-reads the style, it does not just redraw.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get mapRetry;

  /// The title while the map's archive and style are being read, in place of the map. It exists so the wait is distinguishable from a failure: before this, the wait was a bare spinner on an empty screen and read as a screen that had failed to paint.
  ///
  /// In en, this message translates to:
  /// **'Loading the map...'**
  String get mapLoading;

  /// The second line under mapLoading. Says the wait is normal and bounded, so a slow connection does not look like a hang.
  ///
  /// In en, this message translates to:
  /// **'This usually takes a few seconds.'**
  String get mapLoadingHint;

  /// Shown in place of the map when the point the map was asked to show - the pin, the address's saved point, or the position the phone reports - is outside the ground the map file holds. Not a failure: nothing is wrong with the connection, the file simply does not reach this far. Short, and never a raw error.
  ///
  /// In en, this message translates to:
  /// **'This area isn\'t on the map.'**
  String get mapOutsideCoverage;

  /// The second line under mapOutsideCoverage. It exists because the first thing a customer does with a map that shows nothing is blame the signal and try again, which cannot help: the map is a regional extract and this place is outside it. Says what it is not, so the customer stops retrying.
  ///
  /// In en, this message translates to:
  /// **'That\'s the map\'s own limit, not your connection.'**
  String get mapOutsideCoverageDetail;
}

class _LocationLocalizationsDelegate
    extends LocalizationsDelegate<LocationLocalizations> {
  const _LocationLocalizationsDelegate();

  @override
  Future<LocationLocalizations> load(Locale locale) {
    return SynchronousFuture<LocationLocalizations>(
      lookupLocationLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_LocationLocalizationsDelegate old) => false;
}

LocationLocalizations lookupLocationLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return LocationLocalizationsAr();
    case 'en':
      return LocationLocalizationsEn();
  }

  throw FlutterError(
    'LocationLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
