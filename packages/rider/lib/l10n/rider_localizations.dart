import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'rider_localizations_ar.dart';
import 'rider_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of RiderLocalizations
/// returned by `RiderLocalizations.of(context)`.
///
/// Applications need to include `RiderLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/rider_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: RiderLocalizations.localizationsDelegates,
///   supportedLocales: RiderLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the RiderLocalizations.supportedLocales
/// property.
abstract class RiderLocalizations {
  RiderLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static RiderLocalizations of(BuildContext context) {
    return Localizations.of<RiderLocalizations>(context, RiderLocalizations)!;
  }

  static const LocalizationsDelegate<RiderLocalizations> delegate =
      _RiderLocalizationsDelegate();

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

  /// Rider home app bar title
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get riderHomeTitle;

  /// Rider home when nothing is assigned
  ///
  /// In en, this message translates to:
  /// **'No deliveries assigned'**
  String get riderHomeEmptyTitle;

  /// Rider home empty state hint
  ///
  /// In en, this message translates to:
  /// **'When Marketak assigns you an order it shows up here.'**
  String get riderHomeEmptyMessage;

  /// Rider home sign out action
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get riderSignOut;

  /// Shown while the app checks the rider role after sign-in
  ///
  /// In en, this message translates to:
  /// **'Checking your account'**
  String get riderCheckingAccount;

  /// Order code on a rider card
  ///
  /// In en, this message translates to:
  /// **'Order {number}'**
  String riderOrderNumber(String number);

  /// Order step: the bag is ready at the vendor
  ///
  /// In en, this message translates to:
  /// **'Ready for pickup'**
  String get riderStatusReady;

  /// Order step: the rider has the bag
  ///
  /// In en, this message translates to:
  /// **'Picked up'**
  String get riderStatusPickedUp;

  /// Order step: on the way to the customer
  ///
  /// In en, this message translates to:
  /// **'On the way'**
  String get riderStatusOnTheWay;

  /// Order step the app has no label for
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get riderStatusOther;

  /// Time since the bag was ready, under a minute
  ///
  /// In en, this message translates to:
  /// **'Ready just now'**
  String get riderReadyJustNow;

  /// Time since ready, under an hour
  ///
  /// In en, this message translates to:
  /// **'Ready {minutes} min ago'**
  String riderReadyMinutes(String minutes);

  /// Time since ready, an hour or more
  ///
  /// In en, this message translates to:
  /// **'Ready {hours} h {minutes} min ago'**
  String riderReadyHours(String hours, String minutes);

  /// Money amount with currency
  ///
  /// In en, this message translates to:
  /// **'{amount} EGP'**
  String riderAmountEgp(String amount);

  /// Rider home error
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your deliveries.'**
  String get riderLoadError;

  /// Retry button
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get riderRetry;

  /// Banner above the list when a refresh failed
  ///
  /// In en, this message translates to:
  /// **'Can\'t refresh. The times shown may be out of date.'**
  String get riderStaleNotice;

  /// Shown to a non-rider that reaches the rider home
  ///
  /// In en, this message translates to:
  /// **'This account isn\'t a rider'**
  String get riderNotARiderTitle;

  /// Hint for a non-rider
  ///
  /// In en, this message translates to:
  /// **'Sign out and use a rider account. If you think this is a mistake, contact Marketak support.'**
  String get riderNotARiderMessage;

  /// Card line when the backend has no ready time
  ///
  /// In en, this message translates to:
  /// **'Ready time unknown'**
  String get riderReadyUnknown;

  /// Button on the not-a-rider screen
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get riderNotARiderAction;

  /// Rider home when there is no session
  ///
  /// In en, this message translates to:
  /// **'You\'re signed out'**
  String get riderSignedOutTitle;

  /// Hint when signed out
  ///
  /// In en, this message translates to:
  /// **'Sign in again to see your deliveries.'**
  String get riderSignedOutMessage;

  /// Button when signed out
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get riderSignedOutAction;

  /// Section: vendor and branch
  ///
  /// In en, this message translates to:
  /// **'Pick up from'**
  String get riderVendorSection;

  /// Section: customer
  ///
  /// In en, this message translates to:
  /// **'Deliver to'**
  String get riderCustomerSection;

  /// Section: items in this bag
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get riderItemsSection;

  /// Button: call the customer
  ///
  /// In en, this message translates to:
  /// **'Call customer'**
  String get riderCallCustomer;

  /// Button: call the vendor branch
  ///
  /// In en, this message translates to:
  /// **'Call branch'**
  String get riderCallBranch;

  /// One item line: quantity and name
  ///
  /// In en, this message translates to:
  /// **'{quantity} × {name}'**
  String riderItemLine(String quantity, String name);

  /// Label above the cash amount the rider collects
  ///
  /// In en, this message translates to:
  /// **'Cash to collect'**
  String get riderCashToCollect;

  /// Delivery fee line, amount already formatted
  ///
  /// In en, this message translates to:
  /// **'Delivery fee {amount}'**
  String riderDeliveryFee(String amount);

  /// Explains the delivery fee is not repeated on each bag
  ///
  /// In en, this message translates to:
  /// **'Charged once for the order.'**
  String get riderDeliveryFeeNote;

  /// The order's delivery fee was already recorded
  ///
  /// In en, this message translates to:
  /// **'Already collected on this order.'**
  String get riderDeliveryFeeCollected;

  /// Next-step button when the bag is ready
  ///
  /// In en, this message translates to:
  /// **'Mark as picked up'**
  String get riderActionPickedUp;

  /// Next-step button after pickup
  ///
  /// In en, this message translates to:
  /// **'Mark as on the way'**
  String get riderActionOnTheWay;

  /// Next-step button when on the way
  ///
  /// In en, this message translates to:
  /// **'Mark as delivered'**
  String get riderActionDelivered;

  /// Confirm dialog title for the delivered step
  ///
  /// In en, this message translates to:
  /// **'Delivered?'**
  String get riderDeliveredConfirmTitle;

  /// Confirm dialog body for the delivered step, with the bag's cash amount
  ///
  /// In en, this message translates to:
  /// **'Confirm only after you handed over the order and collected {amount} for this bag. This can\'t be undone.'**
  String riderDeliveredConfirmBody(String amount);

  /// Confirm button
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get riderConfirm;

  /// Cancel button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get riderCancel;

  /// The step on screen was out of date
  ///
  /// In en, this message translates to:
  /// **'This order was already moved on. Go back to refresh your list.'**
  String get riderStepWrong;

  /// The order was taken off this rider
  ///
  /// In en, this message translates to:
  /// **'This order is no longer assigned to you.'**
  String get riderStepNotYours;

  /// A step call failed
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save that step. Try again.'**
  String get riderStepFailed;

  /// No description provided for @riderFoodLine.
  ///
  /// In en, this message translates to:
  /// **'Food {amount}'**
  String riderFoodLine(Object amount);
}

class _RiderLocalizationsDelegate
    extends LocalizationsDelegate<RiderLocalizations> {
  const _RiderLocalizationsDelegate();

  @override
  Future<RiderLocalizations> load(Locale locale) {
    return SynchronousFuture<RiderLocalizations>(
      lookupRiderLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_RiderLocalizationsDelegate old) => false;
}

RiderLocalizations lookupRiderLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return RiderLocalizationsAr();
    case 'en':
      return RiderLocalizationsEn();
  }

  throw FlutterError(
    'RiderLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
