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
  /// **'No orders assigned'**
  String get riderHomeEmptyTitle;

  /// Rider home empty state hint
  ///
  /// In en, this message translates to:
  /// **'When your market assigns you an order, it shows up here.'**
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

  /// Time since the order was ready; duration is a minutes or hours phrase
  ///
  /// In en, this message translates to:
  /// **'Ready {duration} ago'**
  String riderReadyAgo(String duration);

  /// A number of minutes, spelled out
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String riderDurationMinutes(int count);

  /// A number of hours, spelled out
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String riderDurationHours(int count);

  /// Joins an hours phrase and a minutes phrase
  ///
  /// In en, this message translates to:
  /// **'{first} and {second}'**
  String riderDurationAnd(String first, String second);

  /// Money amount with currency
  ///
  /// In en, this message translates to:
  /// **'{amount} EGP'**
  String riderAmountEgp(String amount);

  /// Rider home error
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your orders.'**
  String get riderLoadError;

  /// Retry button
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get riderRetry;

  /// Banner above the list when a refresh failed
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh. The times below may be out of date.'**
  String get riderStaleNotice;

  /// Shown to a non-rider that reaches the rider home
  ///
  /// In en, this message translates to:
  /// **'This account isn\'t a rider'**
  String get riderNotARiderTitle;

  /// Hint for a non-rider
  ///
  /// In en, this message translates to:
  /// **'Sign out and sign in with a rider account. If that\'s wrong, contact Marketak support.'**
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
  /// **'Sign in again to see your orders.'**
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

  /// Section: items in this order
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

  /// Label above the food cash when the server cannot name the total yet
  ///
  /// In en, this message translates to:
  /// **'Food cash'**
  String get riderFoodCash;

  /// Another part of the order could be delivered first and take the delivery fee, so this card names no total
  ///
  /// In en, this message translates to:
  /// **'Delivery fee {amount}, collected with the first part delivered.'**
  String riderFeeWithFirst(String amount);

  /// Delivered confirmation when the server has no total: food and fee as two amounts
  ///
  /// In en, this message translates to:
  /// **'Only confirm once you handed over the order and took {food} for the food. Take the delivery fee {fee} too, unless it was already collected on this order. This can\'t be undone.'**
  String riderDeliveredConfirmBodyFeeOpen(String food, String fee);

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

  /// Confirm dialog body for the delivered step, with the amount to collect
  ///
  /// In en, this message translates to:
  /// **'Only confirm once you handed over the order and took {amount}. This can\'t be undone.'**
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
  /// **'This order moved on already. Go back and refresh your list.'**
  String get riderStepWrong;

  /// The order was taken off this rider
  ///
  /// In en, this message translates to:
  /// **'This order isn\'t yours any more.'**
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

  /// Title of the rider's profile screen
  ///
  /// In en, this message translates to:
  /// **'My account'**
  String get riderProfileTitle;

  /// Orders app bar entry to the profile, next to a person icon
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get riderAccountEntry;

  /// Profile section title for the language choice
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get riderLanguageSection;

  /// Language option, written in its own language
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get riderLanguageArabic;

  /// Language option, written in its own language
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get riderLanguageEnglish;

  /// Profile button that dials support
  ///
  /// In en, this message translates to:
  /// **'Call support'**
  String get riderCallSupport;

  /// Profile button that opens a WhatsApp chat with support
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get riderWhatsapp;

  /// Profile footer button to log out
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get riderLogOut;

  /// Log out confirmation title
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get riderLogOutTitle;

  /// Log out confirmation body
  ///
  /// In en, this message translates to:
  /// **'You won\'t get orders'**
  String get riderLogOutBody;

  /// Log out confirmation: primary button, keeps the rider signed in
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get riderLogOutStay;

  /// Log out confirmation: secondary button, signs out
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get riderLogOutConfirm;

  /// Shown instead of the log out dialog while the rider has an unfinished order
  ///
  /// In en, this message translates to:
  /// **'You have an order in progress. Finish it first.'**
  String get riderLogOutBlocked;

  /// Single button that closes a refusal notice
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get riderOk;

  /// Online pill, rider is online
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get riderOnline;

  /// Online pill, rider is offline
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get riderOffline;

  /// Go offline confirmation title
  ///
  /// In en, this message translates to:
  /// **'Go offline?'**
  String get riderOfflineTitle;

  /// Go offline confirmation body
  ///
  /// In en, this message translates to:
  /// **'You won\'t get new orders'**
  String get riderOfflineBody;

  /// Go offline confirmation: primary button, keeps the rider online
  ///
  /// In en, this message translates to:
  /// **'No, stay online'**
  String get riderStayOnline;

  /// Go offline confirmation: secondary button, goes offline
  ///
  /// In en, this message translates to:
  /// **'Yes, take a break'**
  String get riderTakeBreak;

  /// Server refused going offline: the rider has an unfinished order
  ///
  /// In en, this message translates to:
  /// **'You can\'t go offline while you have an unfinished order.'**
  String get riderRefusedActivePart;

  /// Server refused: no rider row, with support reachable
  ///
  /// In en, this message translates to:
  /// **'Your account isn\'t set up as a rider yet. Call support.'**
  String get riderRefusedNoRiderRowSupport;

  /// Server refused: no rider row, no support reachable
  ///
  /// In en, this message translates to:
  /// **'Your account isn\'t set up as a rider yet.'**
  String get riderRefusedNoRiderRow;

  /// A write did not go through, the screen kept its old state
  ///
  /// In en, this message translates to:
  /// **'Didn\'t change. Try again.'**
  String get riderWriteFailed;

  /// Profile footer button to ask for account deletion
  ///
  /// In en, this message translates to:
  /// **'Request account deletion'**
  String get riderDeleteRow;

  /// Profile footer, replaces the deletion button once a request is in
  ///
  /// In en, this message translates to:
  /// **'Deletion request sent'**
  String get riderDeleteRowSent;

  /// Title of the deletion request screen
  ///
  /// In en, this message translates to:
  /// **'Request account deletion'**
  String get riderDeleteTitle;

  /// Deletion screen, first point
  ///
  /// In en, this message translates to:
  /// **'Your request goes to the team. Your account keeps working until they confirm'**
  String get riderDeleteBlockTeam;

  /// Deletion screen, second point
  ///
  /// In en, this message translates to:
  /// **'If you have an order in progress, finish it first'**
  String get riderDeleteBlockOrder;

  /// Deletion screen, third point
  ///
  /// In en, this message translates to:
  /// **'If you have cash from deliveries, hand it in before we close your account'**
  String get riderDeleteBlockCash;

  /// Deletion screen primary button
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get riderDeleteSend;

  /// Deletion screen link that goes back
  ///
  /// In en, this message translates to:
  /// **'No, leave it'**
  String get riderDeleteNo;

  /// Server refused the deletion request: unfinished order
  ///
  /// In en, this message translates to:
  /// **'You can\'t ask to delete your account while you have an unfinished order.'**
  String get riderRefusedDeleteActivePart;

  /// Server refused the deletion request: cash not handed in. Written to fill a gap in the spec
  ///
  /// In en, this message translates to:
  /// **'You have cash from deliveries. Hand it in first.'**
  String get riderRefusedCashUnsettled;

  /// Deletion request recorded, with the rider's phone
  ///
  /// In en, this message translates to:
  /// **'Request sent. We\'ll call you on {phone}.'**
  String riderDeleteSentPhone(String phone);

  /// Deletion request recorded, no phone on the profile
  ///
  /// In en, this message translates to:
  /// **'Request sent. We\'ll be in touch.'**
  String get riderDeleteSentNoPhone;

  /// Profile footer, app version
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String riderVersion(String version);

  /// Profile could not be loaded and there is nothing to show
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your account. Try again'**
  String get riderAccountLoadError;

  /// Button that retries a failed load
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get riderTryAgain;

  /// Extra line when the server says the rider has an unfinished order that the orders list does not show
  ///
  /// In en, this message translates to:
  /// **'One of your orders isn\'t in the list. Call support.'**
  String get riderUnfinishedHidden;

  /// Same line when support cannot be reached from the app
  ///
  /// In en, this message translates to:
  /// **'One of your orders isn\'t in the list.'**
  String get riderUnfinishedHiddenNoSupport;

  /// Pill shown when the online status could not be read; tapping it reads again
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check your status. Tap to try again'**
  String get riderPresenceUnknown;

  /// In AppLocalizations of the rider app: the settings row that opens the rider side.
  String get riderModeLabel;

  /// The hint under [riderModeLabel].
  String get riderModeHint;

  /// The row on the rider home that opens the customer app.
  String get riderShopAsCustomer;

  String get riderDoneTabNow;

  String get riderDoneTabDone;

  String get riderDoneNetLabel;

  String get riderDoneCurrency;

  String get riderDoneSignOwe;

  String get riderDoneSignOwed;

  String get riderDoneSignZero;

  String get riderDoneSignZeroSub;

  String get riderDoneNetCaption;

  String get riderDoneNetSupport;

  String get riderDoneRowCollected;

  String get riderDoneRowSettlement;

  String get riderDoneRowPayout;

  String get riderDoneRowEarning;

  String get riderDoneRowOther;

  String get riderDoneTagUp;

  String get riderDoneTagDown;

  String get riderDoneTagCompanyDown;

  String get riderDoneOlder;

  String get riderDoneEmpty;

  String get riderDoneError;

  String get riderDoneRetry;

  String get riderDoneMoreFailed;

  String get riderDoneTagEarning;

  String get riderDoneTagOther;

  String get riderDoneNetSupportOwe;

  String riderDoneWhen(String day, String time);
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
