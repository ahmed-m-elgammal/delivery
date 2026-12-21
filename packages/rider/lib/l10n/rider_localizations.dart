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

  /// Said when a refused request asks again before the server's cooldown since the decision has passed.
  ///
  /// In en, this message translates to:
  /// **'You can ask again a day after the team\'s answer'**
  String get riderRequestCooldown;

  /// Label of the access code field on the become-a-rider screen.
  ///
  /// In en, this message translates to:
  /// **'Access code'**
  String get riderRequestCodeLabel;

  /// Heading over the access code field: the team can give a single-use code.
  ///
  /// In en, this message translates to:
  /// **'Have a code?'**
  String get riderRequestCodeSection;

  /// Button that redeems the typed access code.
  ///
  /// In en, this message translates to:
  /// **'Use code'**
  String get riderRequestCodeSubmit;

  /// One line for a code that is wrong, expired, used up or revoked: the app must not say which.
  ///
  /// In en, this message translates to:
  /// **'This code didn\'t work. Check it with the team.'**
  String get riderRequestCodeUnusable;

  /// Said when driver mode was taken away and only the team puts it back.
  ///
  /// In en, this message translates to:
  /// **'Your rider access is off. Contact support to turn it back on'**
  String get riderRequestNotEligible;

  /// Said when a turned-down applicant tries a code. The decision stands and no code changes it, so it points at the two things that do work: asking again (the button on the same screen) and the team.
  ///
  /// In en, this message translates to:
  /// **'Your request was turned down, and a code can\'t change that. Ask again or talk to the team.'**
  String get riderRequestRejectedCode;

  /// Button on a waiting request that reads the row again, in case the team has just decided.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get riderRequestRefresh;

  /// Orders app bar entry to the profile, next to a person icon
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get riderAccountEntry;

  /// Profile could not be loaded and there is nothing to show
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your account. Try again'**
  String get riderAccountLoadError;

  /// Next-step button when on the way
  ///
  /// In en, this message translates to:
  /// **'Mark as delivered'**
  String get riderActionDelivered;

  /// Next-step button after pickup
  ///
  /// In en, this message translates to:
  /// **'Mark as on the way'**
  String get riderActionOnTheWay;

  /// Next-step button when the bag is ready
  ///
  /// In en, this message translates to:
  /// **'Mark as picked up'**
  String get riderActionPickedUp;

  /// Money amount with currency
  ///
  /// In en, this message translates to:
  /// **'{amount} EGP'**
  String riderAmountEgp(String amount);

  /// The Account row when rider mode was turned off, and the notice on the rider home.
  ///
  /// In en, this message translates to:
  /// **'Your rider access is off'**
  String get riderAccessOff;

  /// Names the back arrow in the app bar, on a long press and for a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get riderBackAction;

  /// Button: call the vendor branch
  ///
  /// In en, this message translates to:
  /// **'Call branch'**
  String get riderCallBranch;

  /// Button: call the customer
  ///
  /// In en, this message translates to:
  /// **'Call customer'**
  String get riderCallCustomer;

  /// Profile button that dials support
  ///
  /// In en, this message translates to:
  /// **'Call support'**
  String get riderCallSupport;

  /// Cancel button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get riderCancel;

  /// Label above the cash amount the rider collects
  ///
  /// In en, this message translates to:
  /// **'You collect from the customer'**
  String get riderCashToCollect;

  /// Shown while the app checks the rider role after sign-in
  ///
  /// In en, this message translates to:
  /// **'Checking your account'**
  String get riderCheckingAccount;

  /// Confirm button
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get riderConfirm;

  /// Section: customer
  ///
  /// In en, this message translates to:
  /// **'Deliver to'**
  String get riderCustomerSection;

  /// Deletion screen, third point
  ///
  /// In en, this message translates to:
  /// **'If you have cash from deliveries, hand it in before we close your account'**
  String get riderDeleteBlockCash;

  /// Deletion screen, second point
  ///
  /// In en, this message translates to:
  /// **'If you have an order in progress, finish it first'**
  String get riderDeleteBlockOrder;

  /// Deletion screen, first point
  ///
  /// In en, this message translates to:
  /// **'Your request goes to the team. Your account keeps working until they confirm'**
  String get riderDeleteBlockTeam;

  /// Deletion screen link that goes back
  ///
  /// In en, this message translates to:
  /// **'No, leave it'**
  String get riderDeleteNo;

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

  /// Deletion screen primary button
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get riderDeleteSend;

  /// Deletion request recorded, no phone on the profile
  ///
  /// In en, this message translates to:
  /// **'Request sent. We\'ll be in touch.'**
  String get riderDeleteSentNoPhone;

  /// Deletion request recorded, with the rider's phone
  ///
  /// In en, this message translates to:
  /// **'Request sent. We\'ll call you on {phone}.'**
  String riderDeleteSentPhone(String phone);

  /// Title of the deletion request screen
  ///
  /// In en, this message translates to:
  /// **'Request account deletion'**
  String get riderDeleteTitle;

  /// Confirm dialog body for the delivered step, with the amount to collect
  ///
  /// In en, this message translates to:
  /// **'Only confirm once you handed over the order and took {amount}. This can\'t be undone.'**
  String riderDeliveredConfirmBody(String amount);

  /// Delivered confirmation when the server has no total: food and fee as two amounts
  ///
  /// In en, this message translates to:
  /// **'Only confirm once you handed over the order and took {food} for the food. Take the delivery fee {fee} too, unless it was already collected on this order. This can\'t be undone.'**
  String riderDeliveredConfirmBodyFeeOpen(String food, String fee);

  /// Confirm dialog title for the delivered step
  ///
  /// In en, this message translates to:
  /// **'Delivered?'**
  String get riderDeliveredConfirmTitle;

  /// Delivery fee line, amount already formatted
  ///
  /// In en, this message translates to:
  /// **'Delivery fee to the company {amount}'**
  String riderDeliveryFee(String amount);

  /// The order's delivery fee was already recorded
  ///
  /// In en, this message translates to:
  /// **'The delivery fee was already collected on this order.'**
  String get riderDeliveryFeeCollected;

  /// Explains the delivery fee is not repeated on each bag
  ///
  /// In en, this message translates to:
  /// **'Not your money. You collect it once per order.'**
  String get riderDeliveryFeeNote;

  /// Button: open the stop's own pin in the device maps app
  ///
  /// In en, this message translates to:
  /// **'Directions'**
  String get riderDirections;

  /// The period figure's label: the earnings over every ledger entry the app has loaded, dated from the oldest of them
  ///
  /// In en, this message translates to:
  /// **'Since {day}'**
  String riderMoneySince(String day);

  /// The earnings figure for today, from midnight on the phone's own calendar
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get riderMoneyToday;

  /// The today figure when the ledger did not page back past midnight: it is a floor, not the whole day
  ///
  /// In en, this message translates to:
  /// **'Today so far'**
  String get riderMoneyTodaySoFar;

  /// Column on an order's ledger row: the cash he took on that order
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get riderDoneColCollected;

  /// Column on an order's ledger row: the fee less commission, his cut of that order. Ali asked for this word himself (8 Dec 2026), so it is the one allowed use of earned on this screen
  ///
  /// In en, this message translates to:
  /// **'Earned'**
  String get riderDoneColEarned;

  /// Column on an order's ledger row: what the order leaves him owing the company, collected less earned
  ///
  /// In en, this message translates to:
  /// **'Owes'**
  String get riderDoneColOwes;

  /// Currency printed small beside the net figure
  ///
  /// In en, this message translates to:
  /// **'EGP'**
  String get riderDoneCurrency;

  /// Done tab with no ledger rows
  ///
  /// In en, this message translates to:
  /// **'No entries yet'**
  String get riderDoneEmpty;

  /// Done tab could not read the statement
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load. Try again'**
  String get riderDoneError;

  /// The see older page failed; the button stays
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load older entries.'**
  String get riderDoneMoreFailed;

  /// Under a negative net figure when support can be called
  ///
  /// In en, this message translates to:
  /// **'Call support'**
  String get riderDoneNetSupport;

  /// Button that loads the next page of ledger rows
  ///
  /// In en, this message translates to:
  /// **'See older'**
  String get riderDoneOlder;

  /// Retry button on the Done tab error state
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get riderDoneRetry;

  /// Ledger row: cash_collected
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get riderDoneRowCollected;

  /// Ledger row: rider_earning. Never says earned or paid
  ///
  /// In en, this message translates to:
  /// **'Credited'**
  String get riderDoneRowEarning;

  /// Ledger row: an entry type the app does not know
  ///
  /// In en, this message translates to:
  /// **'Other entry'**
  String get riderDoneRowOther;

  /// Ledger row: settlement with a positive amount (0103 admin_payout). The one place the word paid is allowed
  ///
  /// In en, this message translates to:
  /// **'Paid out'**
  String get riderDoneRowPayout;

  /// Ledger row: settlement with a negative amount
  ///
  /// In en, this message translates to:
  /// **'Handed in'**
  String get riderDoneRowSettlement;

  /// Net figure is positive: the rider owes the company
  ///
  /// In en, this message translates to:
  /// **'You owe the company'**
  String get riderDoneSignOwe;

  /// Net figure is negative: the company owes the rider
  ///
  /// In en, this message translates to:
  /// **'The company owes you'**
  String get riderDoneSignOwed;

  /// Net figure is zero
  ///
  /// In en, this message translates to:
  /// **'You\'re square'**
  String get riderDoneSignZero;

  /// Orders screen, second tab: the rider's account with the company
  ///
  /// In en, this message translates to:
  /// **'Money'**
  String get riderDoneTabDone;

  /// Third tab: the deliveries this rider has finished
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get riderDoneTabHistory;

  /// Orders screen, first tab: the open deliveries
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get riderDoneTabNow;

  /// Rider home app bar title while the money tab is showing
  ///
  /// In en, this message translates to:
  /// **'My money'**
  String get riderDoneTitle;

  /// Row second line: the day and the clock time of the entry
  ///
  /// In en, this message translates to:
  /// **'{day} at {time}'**
  String riderDoneWhen(String day, String time);

  /// The door: the flat number the customer typed at checkout (0156)
  ///
  /// In en, this message translates to:
  /// **'Flat {flat}'**
  String riderDoorFlat(String flat);

  /// The door: the floor the customer typed at checkout (0156)
  ///
  /// In en, this message translates to:
  /// **'Floor {floor}'**
  String riderDoorFloor(String floor);

  /// The door: the building or shop the customer said it is beside (0156)
  ///
  /// In en, this message translates to:
  /// **'Landmark: {landmark}'**
  String riderDoorLandmark(String landmark);

  /// Label over the customer's own note to the rider (0156), above the note itself
  ///
  /// In en, this message translates to:
  /// **'Customer\'s note'**
  String get riderDoorNote;

  /// The quiet button under the step, before pickup: hands the order back to the pool (0155).
  ///
  /// In en, this message translates to:
  /// **'Can\'t take it'**
  String get riderDropAction;

  /// Confirm dialog body: what handing back does, and where the pickup line is.
  ///
  /// In en, this message translates to:
  /// **'It goes back to the pool for another rider. Once you have picked the food up you cannot hand it back, so call support instead.'**
  String get riderDropBody;

  /// Under the step once the order is past pickup: there is no way out but support (0155).
  ///
  /// In en, this message translates to:
  /// **'Call support to hand this order back.'**
  String get riderDropCallSupport;

  /// The outlined button in the drop dialog: the order leaves this rider.
  ///
  /// In en, this message translates to:
  /// **'Hand it back'**
  String get riderDropConfirm;

  /// The filled button in the drop dialog: nothing changes.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get riderDropStay;

  /// Confirm dialog title for handing an order back (0155).
  ///
  /// In en, this message translates to:
  /// **'Hand this order back?'**
  String get riderDropTitle;

  /// Joins an hours phrase and a minutes phrase
  ///
  /// In en, this message translates to:
  /// **'{first} and {second}'**
  String riderDurationAnd(String first, String second);

  /// A number of hours, spelled out
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String riderDurationHours(int count);

  /// A number of minutes, spelled out
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String riderDurationMinutes(int count);

  /// Another part of the order could be delivered first and take the delivery fee, so this card names no total
  ///
  /// In en, this message translates to:
  /// **'Delivery fee to the company {amount}, collected with the first part delivered.'**
  String riderFeeWithFirst(String amount);

  /// Button: no pin for this stop, so open the maps app searching the text address
  ///
  /// In en, this message translates to:
  /// **'Find address'**
  String get riderFindAddress;

  /// What the rider loses with the location permission off, said without a threat
  ///
  /// In en, this message translates to:
  /// **'Location is off, so orders can\'t be sorted by who\'s nearest. Turn it on in your phone\'s settings'**
  String get riderLocationDenied;

  /// Button that opens the phone settings so location can be turned on
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get riderLocationOpenSettings;

  /// Title of the line under the online pill that says where the position goes
  ///
  /// In en, this message translates to:
  /// **'Sharing your location'**
  String get riderLocationSharing;

  /// Line under the online pill: the position is only sent while the app is in front
  ///
  /// In en, this message translates to:
  /// **'Sharing your location while the app is open'**
  String get riderLocationSharingOpen;

  /// The one sentence shown before the system location prompt
  ///
  /// In en, this message translates to:
  /// **'While you\'re online and the app is open, we send your position to the team. That\'s how the list puts the nearest orders first, and how the team knows who\'s out. It stops when you go offline. You can change this any time in your phone\'s settings'**
  String get riderLocationSheetBody;

  /// The one button on the sheet, which goes on to the system prompt
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get riderLocationSheetContinue;

  /// Title of the sheet shown before the system location prompt
  ///
  /// In en, this message translates to:
  /// **'Share your location while you work'**
  String get riderLocationSheetTitle;

  /// The card's line when the address carries no map point (0175): there is no door to route to, so the rider calls on arrival
  ///
  /// In en, this message translates to:
  /// **'No map point for this address. Call the customer when you arrive.'**
  String get riderNoPinCall;

  /// Headline where the cash figure sits, and the money label on a job row, when the customer paid before the rider arrives (0248 collects_at_door false). Never followed by an amount.
  ///
  /// In en, this message translates to:
  /// **'Paid already'**
  String get riderPrepaidPaid;

  /// Under the prepaid headline on the rider's order screen: no money changes hands at the door.
  ///
  /// In en, this message translates to:
  /// **'Nothing to collect from the customer.'**
  String get riderPrepaidNothingToCollect;

  /// Tells the rider where his fee comes from on a prepaid order. Ali, 21 Dec 2026: the rider must get his fee and know he gets it from us.
  ///
  /// In en, this message translates to:
  /// **'Your delivery fee comes from us, not from the customer.'**
  String get riderPrepaidFeeFromUs;

  /// Delivered confirmation on a prepaid order. A separate key, not a zero passed into the cash wording: the rider is collecting nothing.
  ///
  /// In en, this message translates to:
  /// **'Only confirm once you handed over the order. There is nothing to collect, the customer paid already. This can\'t be undone.'**
  String get riderDeliveredConfirmBodyPrepaid;

  /// Label above the food cash when the server cannot name the total yet
  ///
  /// In en, this message translates to:
  /// **'Food cash'**
  String get riderFoodCash;

  /// No description provided for @riderFoodLine.
  ///
  /// In en, this message translates to:
  /// **'Food {amount}'**
  String riderFoodLine(Object amount);

  /// Online pill, the quiet action at the end of the row: stop taking orders
  ///
  /// In en, this message translates to:
  /// **'Go offline'**
  String get riderGoOffline;

  /// Names the support button in the app bar, on a long press and for a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Get help'**
  String get riderHelpAction;

  /// History tab with no finished deliveries
  ///
  /// In en, this message translates to:
  /// **'Nothing finished yet'**
  String get riderHistoryEmpty;

  /// Bar title over the history tab
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get riderHistoryTitle;

  /// Rider home empty state hint
  ///
  /// In en, this message translates to:
  /// **'When your market assigns you an order, it shows up here.'**
  String get riderHomeEmptyMessage;

  /// Rider home when nothing is assigned
  ///
  /// In en, this message translates to:
  /// **'No orders assigned'**
  String get riderHomeEmptyTitle;

  /// Rider home app bar title, the Now tab
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get riderHomeTitle;

  /// One item line: quantity and name
  ///
  /// In en, this message translates to:
  /// **'{quantity} × {name}'**
  String riderItemLine(String quantity, String name);

  /// Section: items in this order
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get riderItemsSection;

  /// How many shops are left to collect from on one order. One order can hold more than one vendor, and each vendor is one pickup.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 pickup} other{{count} pickups}}'**
  String riderJobPickups(int count);

  /// The job card's meta line: how many shops are left, then how long the oldest bag has been ready. One string so the separator is translated with the rest of the line.
  ///
  /// In en, this message translates to:
  /// **'{pickups} · {ago}'**
  String riderJobPickupsAgo(String pickups, String ago);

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

  /// Profile section title for the language choice
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get riderLanguageSection;

  /// Rider home error
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your orders.'**
  String get riderLoadError;

  /// Profile footer button to log out
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get riderLogOut;

  /// Shown instead of the log out dialog while the rider has an unfinished order
  ///
  /// In en, this message translates to:
  /// **'You have an order in progress. Finish it first.'**
  String get riderLogOutBlocked;

  /// Log out confirmation body
  ///
  /// In en, this message translates to:
  /// **'You won\'t get orders'**
  String get riderLogOutBody;

  /// Log out confirmation: secondary button, signs out
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get riderLogOutConfirm;

  /// Log out confirmation: primary button, keeps the rider signed in
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get riderLogOutStay;

  /// Log out confirmation title
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get riderLogOutTitle;

  /// Row hint: what the switch does
  ///
  /// In en, this message translates to:
  /// **'Open your rider app'**
  String get riderModeHint;

  /// Row label: the switch that opens the rider app
  ///
  /// In en, this message translates to:
  /// **'Rider mode'**
  String get riderModeLabel;

  /// Button on the not-a-rider screen
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get riderNotARiderAction;

  /// Button: open a chat with support.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get riderNotARiderContact;

  /// Hint for a non-rider
  ///
  /// In en, this message translates to:
  /// **'Ask the team to turn it back on'**
  String get riderNotARiderMessage;

  /// Under the switch after the phone refused the permission.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off in the phone\'s settings'**
  String get riderNotificationsBlockedHint;

  /// Under the switch, while it is on.
  ///
  /// In en, this message translates to:
  /// **'We will tell you when something new happens on an order you carry'**
  String get riderNotificationsHint;

  /// The switch that asks the phone for permission and turns pushes off again.
  ///
  /// In en, this message translates to:
  /// **'Order notifications'**
  String get riderNotificationsLabel;

  /// Heading over the rider's notification switch.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get riderNotificationsSection;

  /// Online pill, rider is offline
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get riderOffline;

  /// Go offline confirmation body
  ///
  /// In en, this message translates to:
  /// **'You won\'t get new orders. Location sharing stops too'**
  String get riderOfflineBody;

  /// Go offline confirmation title
  ///
  /// In en, this message translates to:
  /// **'Go offline?'**
  String get riderOfflineTitle;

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

  /// Label over the customer's note for the whole order (0232), above the note itself
  ///
  /// In en, this message translates to:
  /// **'Order note'**
  String get riderOrderNote;

  /// Order code on a rider card
  ///
  /// In en, this message translates to:
  /// **'Order {number}'**
  String riderOrderNumber(String number);

  /// The rider holds as many open orders as rider_max_active_claims allows.
  ///
  /// In en, this message translates to:
  /// **'Finish your current delivery first. You can take another when it is done.'**
  String get riderPoolAtCap;

  /// The cash the rider collects at the door: every waiting bag plus the order's one delivery fee.
  ///
  /// In en, this message translates to:
  /// **'You collect'**
  String get riderPoolCash;

  /// Button on a pool card; takes every bag in the order.
  ///
  /// In en, this message translates to:
  /// **'Take this order'**
  String get riderPoolClaim;

  /// The claim is in flight.
  ///
  /// In en, this message translates to:
  /// **'Taking it...'**
  String get riderPoolClaiming;

  /// Distance under a kilometre.
  ///
  /// In en, this message translates to:
  /// **'{metres} m away'**
  String riderPoolDistance(int metres);

  /// Distance past a kilometre.
  ///
  /// In en, this message translates to:
  /// **'{km} km away'**
  String riderPoolDistanceKm(String km);

  /// The pool with nothing in it.
  ///
  /// In en, this message translates to:
  /// **'No orders waiting right now. New ones appear here.'**
  String get riderPoolEmpty;

  /// A claim failed for an unnamed reason.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t take the order. Try again.'**
  String get riderPoolFailed;

  /// The pool card's collect figure already contains the order's delivery fee, so the rider must not add it
  ///
  /// In en, this message translates to:
  /// **'Includes {amount} delivery fee to the company'**
  String riderPoolFeeIncluded(String amount);

  /// Items in the bag(s).
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String riderPoolItems(int count);

  /// Pool card line for a bag with nothing to prepare: it has no ready time, so the card says it can be collected now.
  ///
  /// In en, this message translates to:
  /// **'Nothing to prepare, collect it now'**
  String get riderPoolNoPrep;

  /// The pool is closed while offline.
  ///
  /// In en, this message translates to:
  /// **'Start a shift to see open orders'**
  String get riderPoolOffline;

  /// How many orders wait in the pool.
  ///
  /// In en, this message translates to:
  /// **'{count} open'**
  String riderPoolOpen(int count);

  /// Someone else claimed it first.
  ///
  /// In en, this message translates to:
  /// **'Another rider took this order.'**
  String get riderPoolTaken;

  /// The pool of orders waiting for a rider.
  ///
  /// In en, this message translates to:
  /// **'Open orders'**
  String get riderPoolTitle;

  /// A vendor-linked rider is not on the platform pool.
  ///
  /// In en, this message translates to:
  /// **'Your vendor\'s orders come through your vendor, not this list.'**
  String get riderPoolVendorRider;

  /// Pill shown when the online status could not be read; tapping it reads again
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check your status. Tap to try again'**
  String get riderPresenceUnknown;

  /// Title of the rider's profile screen
  ///
  /// In en, this message translates to:
  /// **'My account'**
  String get riderProfileTitle;

  /// Time since the order was ready; duration is a minutes or hours phrase
  ///
  /// In en, this message translates to:
  /// **'Ready {duration} ago'**
  String riderReadyAgo(String duration);

  /// Time since the bag was ready, under a minute
  ///
  /// In en, this message translates to:
  /// **'Ready just now'**
  String get riderReadyJustNow;

  /// Card line when the backend has no ready time
  ///
  /// In en, this message translates to:
  /// **'Ready time unknown'**
  String get riderReadyUnknown;

  /// Server refused going offline: the rider has an unfinished order
  ///
  /// In en, this message translates to:
  /// **'You can\'t go offline while you have an unfinished order.'**
  String get riderRefusedActivePart;

  /// Server refused the deletion request: cash not handed in. Written to fill a gap in the spec
  ///
  /// In en, this message translates to:
  /// **'You have cash from deliveries. Hand it in first.'**
  String get riderRefusedCashUnsettled;

  /// Server refused the deletion request: unfinished order
  ///
  /// In en, this message translates to:
  /// **'You can\'t ask to delete your account while you have an unfinished order.'**
  String get riderRefusedDeleteActivePart;

  /// Server refused: no rider row, no support reachable
  ///
  /// In en, this message translates to:
  /// **'Your account isn\'t set up as a rider yet.'**
  String get riderRefusedNoRiderRow;

  /// Server refused: no rider row, with support reachable
  ///
  /// In en, this message translates to:
  /// **'Your account isn\'t set up as a rider yet. Call support.'**
  String get riderRefusedNoRiderRowSupport;

  /// Names the flag in the app bar, on a long press and for a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get riderReportAction;

  /// Body of the sheet: what choosing a row does.
  ///
  /// In en, this message translates to:
  /// **'Pick what happened and we\'ll send it to support with the order.'**
  String get riderReportBody;

  /// Title of the sheet behind the flag.
  ///
  /// In en, this message translates to:
  /// **'What\'s wrong?'**
  String get riderReportTitle;

  /// The button that opens the profile phone field.
  ///
  /// In en, this message translates to:
  /// **'Add your phone number'**
  String get riderRequestAddPhone;

  /// The button after a no: ask a second time.
  ///
  /// In en, this message translates to:
  /// **'Ask again'**
  String get riderRequestAskAgain;

  /// What the work is, first line.
  ///
  /// In en, this message translates to:
  /// **'You collect cash at the door and hand it in'**
  String get riderRequestBulletCash;

  /// What the work is, second line.
  ///
  /// In en, this message translates to:
  /// **'You pick the orders you take from the open list'**
  String get riderRequestBulletPick;

  /// What the work is, third line.
  ///
  /// In en, this message translates to:
  /// **'You start a shift when you\'re ready and finish it when you want'**
  String get riderRequestBulletShift;

  /// The button that takes a pending request back, and the dialog button that does it.
  ///
  /// In en, this message translates to:
  /// **'Cancel request'**
  String get riderRequestCancel;

  /// Second line of the cancel dialog: nothing is lost by cancelling.
  ///
  /// In en, this message translates to:
  /// **'You can send it again any time'**
  String get riderRequestCancelBody;

  /// Title of the cancel dialog.
  ///
  /// In en, this message translates to:
  /// **'Cancel your request?'**
  String get riderRequestCancelTitle;

  /// When Ali decided, on a rejected or revoked row.
  ///
  /// In en, this message translates to:
  /// **'Decided {date}'**
  String riderRequestDecidedOn(String date);

  /// The read of the account own row failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your request'**
  String get riderRequestLoadError;

  /// Second line under the load error.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get riderRequestLoadErrorHint;

  /// The Account row when the last request was refused.
  ///
  /// In en, this message translates to:
  /// **'Not approved this time'**
  String get riderRequestNotApproved;

  /// What happens to a request that is waiting.
  ///
  /// In en, this message translates to:
  /// **'The team reviews every request. We\'ll tell you when it\'s decided'**
  String get riderRequestPendingBody;

  /// Headline once the request is waiting for Ali.
  ///
  /// In en, this message translates to:
  /// **'Your request is with the team'**
  String get riderRequestPendingTitle;

  /// The amber notice: a request needs a number Ali can ring.
  ///
  /// In en, this message translates to:
  /// **'We need a phone number to call you about your request'**
  String get riderRequestPhoneNeeded;

  /// A refused request may be sent again.
  ///
  /// In en, this message translates to:
  /// **'If something changes, you can ask again'**
  String get riderRequestRejectedBody;

  /// Headline for an account whose request was refused.
  ///
  /// In en, this message translates to:
  /// **'Your request wasn\'t approved'**
  String get riderRequestRejectedTitle;

  /// Rider mode was turned off; the account may ask for it back.
  ///
  /// In en, this message translates to:
  /// **'Only the team can turn it back on. Contact support'**
  String get riderRequestRevokedBody;

  /// The line under the Account row for an account that never asked.
  ///
  /// In en, this message translates to:
  /// **'Deliver orders in your city'**
  String get riderRequestRowHint;

  /// The Account row, and the title of the screen behind it.
  ///
  /// In en, this message translates to:
  /// **'Deliver with Marketak'**
  String get riderRequestRowTitle;

  /// The button that sends the request.
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get riderRequestSend;

  /// The request did not reach the server.
  ///
  /// In en, this message translates to:
  /// **'Didn\'t send. Try again'**
  String get riderRequestSendFailed;

  /// When the request was sent, on the waiting screen.
  ///
  /// In en, this message translates to:
  /// **'Sent {date}'**
  String riderRequestSentOn(String date);

  /// The Account row while the request waits for Ali.
  ///
  /// In en, this message translates to:
  /// **'Request sent, waiting for review'**
  String get riderRequestSentWaiting;

  /// Retry button
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get riderRetry;

  /// Profile section title over log out and the deletion request
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get riderSectionAccount;

  /// Profile section title over the ways to reach support
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get riderSectionSupport;

  /// Refusal: a start while a shift is already running
  ///
  /// In en, this message translates to:
  /// **'You\'re already on a shift'**
  String get riderShiftAlreadyOpen;

  /// Shift screen figure: the customers' cash taken in the period
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get riderShiftCollected;

  /// Shift screen figure: orders finished in the period
  ///
  /// In en, this message translates to:
  /// **'Deliveries'**
  String get riderShiftDeliveries;

  /// Shift screen figure: his cut of the delivery fees in the period
  ///
  /// In en, this message translates to:
  /// **'Earned'**
  String get riderShiftEarned;

  /// The action that closes the shift
  ///
  /// In en, this message translates to:
  /// **'End shift'**
  String get riderShiftEnd;

  /// Refusal: the shift cannot end while a delivery is unfinished
  ///
  /// In en, this message translates to:
  /// **'You can\'t end your shift while you have an unfinished order.'**
  String get riderShiftEndActivePart;

  /// End dialog: the cash he is holding, and when to hand it in
  ///
  /// In en, this message translates to:
  /// **'You collected {cash} in cash on this shift. Hand it in when the team settles with you'**
  String riderShiftEndBody(String cash);

  /// End dialog title
  ///
  /// In en, this message translates to:
  /// **'End your shift?'**
  String get riderShiftEndTitle;

  /// Shift screen: when the period closed
  ///
  /// In en, this message translates to:
  /// **'Shift ended {time}'**
  String riderShiftEndedAt(String time);

  /// Shift screen after the end: what the period collected
  ///
  /// In en, this message translates to:
  /// **'Shift ended. Cash you collected: {cash}'**
  String riderShiftEndedCash(String cash);

  /// The shift could not be read and there is nothing to show
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your shift. Try again'**
  String get riderShiftError;

  /// Presence line: no shift is running
  ///
  /// In en, this message translates to:
  /// **'Not on shift'**
  String get riderShiftNotOn;

  /// Refusal: an end with no shift running
  ///
  /// In en, this message translates to:
  /// **'You\'re not on a shift'**
  String get riderShiftNotOpen;

  /// Refusal: a shift id that is not the caller's
  ///
  /// In en, this message translates to:
  /// **'That shift isn\'t yours'**
  String get riderShiftNotYours;

  /// Shift screen: the way to the money tab
  ///
  /// In en, this message translates to:
  /// **'Open my money'**
  String get riderShiftOpenMoney;

  /// Shift screen: when the period started, and how long it has run
  ///
  /// In en, this message translates to:
  /// **'{start} to now, {duration}'**
  String riderShiftRange(String start, String duration);

  /// Presence caption: when the running shift started
  ///
  /// In en, this message translates to:
  /// **'On shift since {time}'**
  String riderShiftSince(String time);

  /// Presence action: opens a shift
  ///
  /// In en, this message translates to:
  /// **'Start shift'**
  String get riderShiftStart;

  /// End dialog: keep the shift running
  ///
  /// In en, this message translates to:
  /// **'Stay on shift'**
  String get riderShiftStay;

  /// The shift screen's title
  ///
  /// In en, this message translates to:
  /// **'This shift'**
  String get riderShiftTitle;

  /// Row on the rider home: open the customer app
  ///
  /// In en, this message translates to:
  /// **'Shop as a customer'**
  String get riderShopAsCustomer;

  /// Rider home sign out action
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get riderSignOut;

  /// Button when signed out
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get riderSignedOutAction;

  /// Hint when signed out
  ///
  /// In en, this message translates to:
  /// **'Sign in again to see your orders.'**
  String get riderSignedOutMessage;

  /// Rider home when there is no session
  ///
  /// In en, this message translates to:
  /// **'You\'re signed out'**
  String get riderSignedOutTitle;

  /// Banner above the list when a refresh failed
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh. The times below may be out of date.'**
  String get riderStaleNotice;

  /// Order step: the system accepted a part with nothing to prepare, so the rider can collect it now
  ///
  /// In en, this message translates to:
  /// **'Ready to collect'**
  String get riderStatusAccepted;

  /// Terminal status on a history row: the order was cancelled
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get riderStatusCancelled;

  /// Terminal status on a history row: the order was delivered
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get riderStatusDelivered;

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

  /// Order step: the rider has the bag
  ///
  /// In en, this message translates to:
  /// **'Picked up'**
  String get riderStatusPickedUp;

  /// Order step: the bag is ready at the vendor
  ///
  /// In en, this message translates to:
  /// **'Ready for pickup'**
  String get riderStatusReady;

  /// Terminal status on a history row: the vendor rejected the order
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get riderStatusRejected;

  /// Go offline confirmation: primary button, keeps the rider online
  ///
  /// In en, this message translates to:
  /// **'No, stay online'**
  String get riderStayOnline;

  /// The last step: the customer has the food.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get riderStepDelivered;

  /// A step call failed
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save that step. Try again.'**
  String get riderStepFailed;

  /// The order was taken off this rider
  ///
  /// In en, this message translates to:
  /// **'This order isn\'t yours any more.'**
  String get riderStepNotYours;

  /// The middle step: the food is in the bag.
  ///
  /// In en, this message translates to:
  /// **'Picked up'**
  String get riderStepPickedUp;

  /// The first of the three steps under the status pill: the ride to the shop.
  ///
  /// In en, this message translates to:
  /// **'To restaurant'**
  String get riderStepToRestaurant;

  /// The step on screen was out of date
  ///
  /// In en, this message translates to:
  /// **'This order moved on already. Go back and refresh your list.'**
  String get riderStepWrong;

  /// The swipe on the last step; the confirmation dialog follows it.
  ///
  /// In en, this message translates to:
  /// **'Swipe to confirm delivery'**
  String get riderSwipeDelivered;

  /// The swipe once the food is collected: it tells the customer the rider is moving.
  ///
  /// In en, this message translates to:
  /// **'Swipe: I\'m on the way'**
  String get riderSwipeOnTheWay;

  /// The swipe under the screen while the bag is at ready: it marks the food collected.
  ///
  /// In en, this message translates to:
  /// **'Swipe to confirm pickup'**
  String get riderSwipePickedUp;

  /// Go offline confirmation: secondary button, goes offline
  ///
  /// In en, this message translates to:
  /// **'Yes, take a break'**
  String get riderTakeBreak;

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

  /// Section: vendor and branch
  ///
  /// In en, this message translates to:
  /// **'Pick up from'**
  String get riderVendorSection;

  /// Profile footer, app version
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String riderVersion(String version);

  /// Profile button that opens a WhatsApp chat with support
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get riderWhatsapp;

  /// A write did not go through, the screen kept its old state
  ///
  /// In en, this message translates to:
  /// **'Didn\'t change. Try again.'**
  String get riderWriteFailed;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'Customer refused the order'**
  String get riderRefuseAction;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'Why did the customer refuse?'**
  String get riderRefuseTitle;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'This ends the order for this bag and records it against the customer. It is not charged to you.'**
  String get riderRefuseBody;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'Record that the customer refused?'**
  String get riderRefuseConfirmTitle;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}. The order ends here, you can end your shift or take the next one. This cannot be undone.'**
  String riderRefuseConfirmBody(String reason);

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get riderRefuseKeep;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'Yes, record it'**
  String get riderRefuseConfirm;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'A refusal is already recorded on this order.'**
  String get riderRefuseAlreadyRecorded;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'That reason cannot be recorded from here.'**
  String get riderRefuseNotAllowed;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'Refused'**
  String get riderStatusRefused;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'Wrong item'**
  String get riderRefuseWrongItem;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'An item is missing'**
  String get riderRefuseMissingItem;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'The food is damaged'**
  String get riderRefuseDamaged;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'Cold, or not as described'**
  String get riderRefuseColdOrNotAsDescribed;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'Late past the promised time'**
  String get riderRefuseLatePastPromise;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'The customer changed their mind'**
  String get riderRefuseChangedMind;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'No answer at the door'**
  String get riderRefuseNoAnswer;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'Wrong address'**
  String get riderRefuseWrongAddress;

  /// English: the rider is spoken to, plainly.
  ///
  /// In en, this message translates to:
  /// **'I never arrived'**
  String get riderRefuseRiderNeverArrived;

  /// Card heading over the map of the two ends of the job
  ///
  /// In en, this message translates to:
  /// **'On the map'**
  String get riderMapSection;

  /// The word on the map's dot at the shop. Short: it sits on the map
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get riderMapPickupPin;

  /// The word on the map's dot at the customer. Short: it sits on the map
  ///
  /// In en, this message translates to:
  /// **'Drop-off'**
  String get riderMapDropPin;

  /// Shown instead of the map when the shop has no pin
  ///
  /// In en, this message translates to:
  /// **'The shop has no map point, so the map can\'t show both ends. Its address below still opens in your maps app.'**
  String get riderMapNoPickup;

  /// Shown instead of the map when the customer has no pin
  ///
  /// In en, this message translates to:
  /// **'The customer has no map point, so the map can\'t show both ends. The address below still opens in your maps app.'**
  String get riderMapNoDrop;

  /// Shown instead of the map when neither stop has a pin
  ///
  /// In en, this message translates to:
  /// **'Neither stop has a map point, so there is nothing to put on a map. The addresses below still open in your maps app.'**
  String get riderMapNoPoints;

  /// Shown instead of the map when the map file has no tiles at these points. Not a failure: there is nothing to retry
  ///
  /// In en, this message translates to:
  /// **'The map doesn\'t cover these two places.'**
  String get riderMapUncovered;

  /// The line under riderMapUncovered
  ///
  /// In en, this message translates to:
  /// **'The addresses below still open in your maps app.'**
  String get riderMapUncoveredHint;

  /// The map could not be drawn: the file, the style or the tiles did not arrive
  ///
  /// In en, this message translates to:
  /// **'The map didn\'t load.'**
  String get riderMapFailed;

  /// The second line under riderMapFailed
  ///
  /// In en, this message translates to:
  /// **'That\'s usually a connection problem.'**
  String get riderMapFailedDetail;

  /// The button under riderMapFailed
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get riderMapRetry;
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
