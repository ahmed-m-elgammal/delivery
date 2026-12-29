import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'catalog_localizations_ar.dart';
import 'catalog_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of CatalogLocalizations
/// returned by `CatalogLocalizations.of(context)`.
///
/// Applications need to include `CatalogLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/catalog_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: CatalogLocalizations.localizationsDelegates,
///   supportedLocales: CatalogLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the CatalogLocalizations.supportedLocales
/// property.
abstract class CatalogLocalizations {
  CatalogLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static CatalogLocalizations of(BuildContext context) {
    return Localizations.of<CatalogLocalizations>(
      context,
      CatalogLocalizations,
    )!;
  }

  static const LocalizationsDelegate<CatalogLocalizations> delegate =
      _CatalogLocalizationsDelegate();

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

  /// Home header label above the address
  ///
  /// In en, this message translates to:
  /// **'Deliver to'**
  String get deliverTo;

  /// Home header prompt when the customer has no saved address
  ///
  /// In en, this message translates to:
  /// **'Choose address'**
  String get chooseAddress;

  /// Home search bar hint
  ///
  /// In en, this message translates to:
  /// **'Search shops or products'**
  String get searchHint;

  /// Vendor section title
  ///
  /// In en, this message translates to:
  /// **'Open now near you'**
  String get openNowTitle;

  /// Vendor section title for the shops a customer cannot order from right now
  ///
  /// In en, this message translates to:
  /// **'Closed now'**
  String get closedNowTitle;

  /// Offline vendor section title; the cached open status was last confirmed at the shown time
  ///
  /// In en, this message translates to:
  /// **'Open when last checked'**
  String get openWhenLastCheckedTitle;

  /// Offline vendor section title; the cached closed status was last confirmed at the shown time
  ///
  /// In en, this message translates to:
  /// **'Closed when last checked'**
  String get closedWhenLastCheckedTitle;

  /// Vendor status pill
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get statusOpen;

  /// Vendor status pill
  ///
  /// In en, this message translates to:
  /// **'Busy'**
  String get statusBusy;

  /// Vendor status pill
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get statusClosed;

  /// Currency label for Egyptian pounds
  ///
  /// In en, this message translates to:
  /// **'EGP'**
  String get currencyEgp;

  /// Bottom navigation home tab
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Bottom navigation orders tab
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get navOrders;

  /// Spoken label for the dot on the Orders tab while an order is live
  ///
  /// In en, this message translates to:
  /// **'An order is on its way'**
  String get navOrdersLive;

  /// Bottom navigation profile tab
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// Placeholder tab content
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoon;

  /// Home error state message
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load. Please try again.'**
  String get loadError;

  /// Error state title when the load failed for lack of a connection (tasks 5.21)
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Check your connection.'**
  String get offlineError;

  /// Retry button on the error and offline states
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// Vendor page prep time and fee line
  ///
  /// In en, this message translates to:
  /// **'{etaRange} min · Delivery {fee} {currency}'**
  String vendorPageMeta(String etaRange, String fee, String currency);

  /// No description provided for @vendorCardEta.
  ///
  /// In en, this message translates to:
  /// **'{etaRange} min'**
  String vendorCardEta(Object etaRange);

  /// No description provided for @vendorCardOpensAt.
  ///
  /// In en, this message translates to:
  /// **'Opens {time}'**
  String vendorCardOpensAt(Object time);

  /// No description provided for @vendorCardFee.
  ///
  /// In en, this message translates to:
  /// **'Delivery {fee} {currency}'**
  String vendorCardFee(Object fee, Object currency);

  /// Vendor card: the one meta line, prep time then delivery fee
  ///
  /// In en, this message translates to:
  /// **'{etaRange} min · {fee} {currency}'**
  String vendorCardMeta(Object etaRange, Object fee, Object currency);

  /// Vendor card: the one meta line, with how far the shop is from the customer when the app knows their point
  ///
  /// In en, this message translates to:
  /// **'{etaRange} min · {fee} {currency} · {distance} km'**
  String vendorCardMetaDistance(
    Object etaRange,
    Object fee,
    Object currency,
    Object distance,
  );

  /// Vendor card: the one meta line, with how far the shop is when it is under a kilometre
  ///
  /// In en, this message translates to:
  /// **'{etaRange} min · {fee} {currency} · {distance} m'**
  String vendorCardMetaDistanceM(
    String etaRange,
    String fee,
    String currency,
    String distance,
  );

  /// Home: the banner over shops kept from an older read
  ///
  /// In en, this message translates to:
  /// **'No signal. These shops are from {age} ago - prices may have moved.'**
  String homeStaleBanner(Object age);

  /// How old the kept shops are, in minutes
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{a minute} other{{count} minutes}}'**
  String homeStaleAgeMinutes(int count);

  /// How old the kept shops are, in hours
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{an hour} other{{count} hours}}'**
  String homeStaleAgeHours(int count);

  /// Vendor card: shown only for a vendor that delivers itself
  ///
  /// In en, this message translates to:
  /// **'Shop delivery'**
  String get vendorCardOwnRiders;

  /// Home vendor-kind card for the restaurant kind
  ///
  /// In en, this message translates to:
  /// **'Restaurants'**
  String get kindRestaurants;

  /// Home vendor-kind card one-line subtitle
  ///
  /// In en, this message translates to:
  /// **'All restaurants'**
  String get kindRestaurantsSubtitle;

  /// Home vendor-kind card: the market, supermarket and store kinds share it
  ///
  /// In en, this message translates to:
  /// **'Market'**
  String get kindMarket;

  /// Home vendor-kind card one-line subtitle
  ///
  /// In en, this message translates to:
  /// **'Groceries'**
  String get kindMarketSubtitle;

  /// Home vendor-kind card for the pharmacy kind
  ///
  /// In en, this message translates to:
  /// **'Pharmacy'**
  String get kindPharmacy;

  /// Home vendor-kind card one-line subtitle
  ///
  /// In en, this message translates to:
  /// **'Health products'**
  String get kindPharmacySubtitle;

  /// Home vendor-kind card for the home food made kind
  ///
  /// In en, this message translates to:
  /// **'Home Food Made'**
  String get kindHomeFoodMade;

  /// No description provided for @vendorFeeValue.
  ///
  /// In en, this message translates to:
  /// **'{fee} {currency}'**
  String vendorFeeValue(Object fee, Object currency);

  /// No description provided for @vendorFeeCaption.
  ///
  /// In en, this message translates to:
  /// **'Delivery fee'**
  String get vendorFeeCaption;

  /// No description provided for @vendorTimeCaption.
  ///
  /// In en, this message translates to:
  /// **'Delivery time'**
  String get vendorTimeCaption;

  /// Vendor page info card: the vendor delivers with its own riders.
  ///
  /// In en, this message translates to:
  /// **'Delivered by the shop\'s riders'**
  String get vendorFleetVendor;

  /// Vendor page info card: Marketak fleet delivers.
  ///
  /// In en, this message translates to:
  /// **'Delivered by Marketak riders'**
  String get vendorFleetMarketak;

  /// Vendor page: the heading of the notice a pharmacy's page carries above its menu
  ///
  /// In en, this message translates to:
  /// **'Health products only'**
  String get pharmacyNoticeTitle;

  /// Vendor page: the sentence under that heading - what the shop does not sell
  ///
  /// In en, this message translates to:
  /// **'No medicines are sold here.'**
  String get pharmacyNoticeBody;

  /// Menu sections tab
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get menuAll;

  /// Product sold out badge
  ///
  /// In en, this message translates to:
  /// **'Sold out'**
  String get soldOut;

  /// Bottom cart bar label
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{countText} item} other{{countText} items}} · {total} {currency}'**
  String cartBarLabel(
    int count,
    String countText,
    String total,
    String currency,
  );

  /// Bottom cart bar action
  ///
  /// In en, this message translates to:
  /// **'View cart'**
  String get viewCart;

  /// Vendor menu empty section title
  ///
  /// In en, this message translates to:
  /// **'Nothing in this section yet'**
  String get emptySectionTitle;

  /// The whole menu is empty, with no section chosen: nothing on this page is a section with nothing in it, the shop simply has no dishes yet.
  ///
  /// In en, this message translates to:
  /// **'This shop has nothing to order yet'**
  String get emptyMenuTitle;

  /// Vendor menu empty section action
  ///
  /// In en, this message translates to:
  /// **'Browse the whole menu'**
  String get emptySectionAction;

  /// Orders filter chip
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// Guest-state title on the profile tab (Ali 52467270)
  ///
  /// In en, this message translates to:
  /// **'Sign in to see your profile'**
  String get guestProfileTitle;

  /// Guest-state message on the profile tab
  ///
  /// In en, this message translates to:
  /// **'Your addresses, orders and settings live here'**
  String get guestProfileMessage;

  /// Sign-in call to action on guest states
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// Home section title
  ///
  /// In en, this message translates to:
  /// **'Popular near you'**
  String get popularTitle;

  /// Home section title
  ///
  /// In en, this message translates to:
  /// **'New shops'**
  String get newVendorsTitle;

  /// Snackbar after tapping a promo that carries a code
  ///
  /// In en, this message translates to:
  /// **'Code {code} saved. It will apply in your cart.'**
  String promoCodeSaved(Object code);

  /// Label above the promo code in the offers popup
  ///
  /// In en, this message translates to:
  /// **'Promo code'**
  String get offerCodeLabel;

  /// Offers popup button that sends the promo code to the cart
  ///
  /// In en, this message translates to:
  /// **'Use code'**
  String get offerUseCode;

  /// Offers popup button that dismisses it
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get offerClose;

  /// Dish search screen.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchTitle;

  /// Dish search screen.
  ///
  /// In en, this message translates to:
  /// **'Search a dish or a shop'**
  String get searchDishesHint;

  /// Search: the heading over the last few words this phone remembers
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get searchRecentTitle;

  /// Search: forgets the remembered words
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get searchRecentClear;

  /// Dish search screen.
  ///
  /// In en, this message translates to:
  /// **'Open now'**
  String get searchOpenNow;

  /// Dish search screen.
  ///
  /// In en, this message translates to:
  /// **'Search for any dish'**
  String get searchPromptTitle;

  /// Dish search screen.
  ///
  /// In en, this message translates to:
  /// **'Type a name or pick a category.'**
  String get searchPromptMessage;

  /// No description provided for @searchPromptWithoutCategories.
  ///
  /// In en, this message translates to:
  /// **'Type a dish or shop name.'**
  String get searchPromptWithoutCategories;

  /// No description provided for @searchTypeAction.
  ///
  /// In en, this message translates to:
  /// **'Type a search'**
  String get searchTypeAction;

  /// No description provided for @searchAgain.
  ///
  /// In en, this message translates to:
  /// **'Search again'**
  String get searchAgain;

  /// Dish search screen.
  ///
  /// In en, this message translates to:
  /// **'Nothing found'**
  String get searchNoResultsTitle;

  /// Dish search screen.
  ///
  /// In en, this message translates to:
  /// **'Try another word or turn off Open now.'**
  String get searchNoResultsMessage;

  /// Dish search screen.
  ///
  /// In en, this message translates to:
  /// **'Search is not working right now'**
  String get searchErrorTitle;

  /// Dish search screen.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get searchErrorMessage;

  /// Dish search screen.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get searchRetry;

  /// Vendor page: shown where the branch's address belongs, when the branch has not set one. Customer words, never the internal note the field may hold
  ///
  /// In en, this message translates to:
  /// **'Address not available'**
  String get vendorNoAddress;

  /// Vendor page: shown where the branch's address belongs when the read that carries it failed. Not the same as the vendor having no address
  ///
  /// In en, this message translates to:
  /// **'Address could not be loaded'**
  String get vendorAddressUnavailable;

  /// Vendor page: heading over the week's opening hours
  ///
  /// In en, this message translates to:
  /// **'Opening hours'**
  String get vendorHoursTitle;

  /// Vendor page: one line of opening hours, e.g. 'Sun - Thu: 9:00 AM - 11:00 PM'
  ///
  /// In en, this message translates to:
  /// **'{days}: {windows}'**
  String vendorHoursLine(String days, String windows);

  /// Vendor page: a run of days that open the same way
  ///
  /// In en, this message translates to:
  /// **'{from} - {to}'**
  String vendorDayRange(String from, String to);

  /// Vendor page: one opening window
  ///
  /// In en, this message translates to:
  /// **'{opens} - {closes}'**
  String vendorWindow(String opens, String closes);

  /// Vendor page: between two windows of a split shift
  ///
  /// In en, this message translates to:
  /// **', '**
  String get vendorWindowSeparator;

  /// Vendor page: a window that closes after midnight
  ///
  /// In en, this message translates to:
  /// **' (next day)'**
  String get vendorNextDay;

  /// Vendor page: a window that opens and closes at the same time, which is a branch open around the clock
  ///
  /// In en, this message translates to:
  /// **'24 hours'**
  String get vendorAllDay;

  /// Vendor page: a holiday or one-off closure running now
  ///
  /// In en, this message translates to:
  /// **'Closed today until {time}'**
  String vendorClosedUntil(String time);

  /// Vendor page: the vendor's own reason for a closure
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String vendorClosedReason(String reason);

  /// Times: the morning marker
  ///
  /// In en, this message translates to:
  /// **'AM'**
  String get timeAm;

  /// Times: the evening marker
  ///
  /// In en, this message translates to:
  /// **'PM'**
  String get timePm;

  /// Weekday name, the server's day 0
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get vendorDaySun;

  /// Weekday name, the server's day 1
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get vendorDayMon;

  /// Weekday name, the server's day 2
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get vendorDayTue;

  /// Weekday name, the server's day 3
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get vendorDayWed;

  /// Weekday name, the server's day 4
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get vendorDayThu;

  /// Weekday name, the server's day 5
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get vendorDayFri;

  /// Weekday name, the server's day 6
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get vendorDaySat;

  /// Vendor page: a closure that ends tomorrow
  ///
  /// In en, this message translates to:
  /// **'Closed until tomorrow {time}'**
  String vendorClosedTomorrow(String time);

  /// Vendor page: a closure that ends on a later day
  ///
  /// In en, this message translates to:
  /// **'Closed until {day} {time}'**
  String vendorClosedOn(String day, String time);

  /// Vendor page: the hours heading names the branch when the vendor has more than one
  ///
  /// In en, this message translates to:
  /// **'Opening hours · {branch}'**
  String vendorHoursTitleBranch(String branch);

  /// Vendor page: the days of the week the branch has no hours
  ///
  /// In en, this message translates to:
  /// **'Closed: {days}'**
  String vendorClosedDays(String days);

  /// Vendor page: between day names in the closed-days line
  ///
  /// In en, this message translates to:
  /// **', '**
  String get vendorDaySeparator;

  /// Item page: heading above the choice groups
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get itemOptionsTitle;

  /// Item page: a single-answer group's hint
  ///
  /// In en, this message translates to:
  /// **'Choose one'**
  String get itemChooseOne;

  /// Item page: a multiple-answer group's limit
  ///
  /// In en, this message translates to:
  /// **'Choose up to {count}'**
  String itemChooseUpTo(int count);

  /// Item page: a group that needs a number of answers
  ///
  /// In en, this message translates to:
  /// **'Choose {count}'**
  String itemChooseAtLeast(int count);

  /// Item page: a group that needs no answer
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get itemOptional;

  /// Item page: a group that must be answered
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get itemRequired;

  /// Item page: the primary action
  ///
  /// In en, this message translates to:
  /// **'Add to cart'**
  String get itemAddToCart;

  /// Menu row: this item is sold with choices
  ///
  /// In en, this message translates to:
  /// **'Choose options'**
  String get itemChooseOptions;

  /// Item page: the price shown before a required choice is made
  ///
  /// In en, this message translates to:
  /// **'from {amount} {currency}'**
  String itemPriceFrom(String amount, String currency);

  /// Item page: label beside the quantity stepper
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get itemQuantity;

  /// Item page: the price read failed
  ///
  /// In en, this message translates to:
  /// **'We could not price this just now. Try again.'**
  String get itemPriceFailed;

  /// Item page: the server says this selection is off sale
  ///
  /// In en, this message translates to:
  /// **'Not available right now'**
  String get itemUnavailable;

  /// Item page: the group still waiting for an answer
  ///
  /// In en, this message translates to:
  /// **'Pick one to continue'**
  String get itemPickOneFirst;

  /// Item page: a choice the vendor switched off
  ///
  /// In en, this message translates to:
  /// **'Sold out'**
  String get itemSoldOutOption;

  /// Item page: an option's add-on, e.g. +5 EGP
  ///
  /// In en, this message translates to:
  /// **'+{price} {currency}'**
  String itemOptionPrice(Object currency, Object price);

  /// Vendor map: the screen title
  ///
  /// In en, this message translates to:
  /// **'Shops on the map'**
  String get vendorMapTitle;

  /// Vendor map: the pin card says the shop is taking orders
  ///
  /// In en, this message translates to:
  /// **'Open now'**
  String get vendorMapOpenNow;

  /// Vendor map: the pin card says the shop is not taking orders
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get vendorMapClosed;

  /// Vendor map: how long the vendor needs before the order is ready
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String vendorMapPrepMinutes(String minutes);

  /// Vendor map: the delivery fee with its currency, e.g. 15 EGP
  ///
  /// In en, this message translates to:
  /// **'Delivery {fee} {currency}'**
  String vendorMapDeliveryFee(String fee, String currency);

  /// Vendor map: straight-line distance from the customer
  ///
  /// In en, this message translates to:
  /// **'{distance} km away'**
  String vendorMapDistance(String distance);

  /// Vendor map: a pill when the vendor has an offer running
  ///
  /// In en, this message translates to:
  /// **'Offer'**
  String get vendorMapOffer;

  /// Vendor map: the tiles or the style failed
  ///
  /// In en, this message translates to:
  /// **'The map could not load'**
  String get vendorMapFailed;

  /// Vendor map: the retry control
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get vendorMapRetry;

  /// Vendor map: not one shop can be placed on the map, so the screen says where they all are instead of why the map is empty. Never a count of what the map lacks
  ///
  /// In en, this message translates to:
  /// **'All the shops are in the list'**
  String get vendorMapOnTheList;

  /// Home header: the toggle that switches the vendor list to the map
  ///
  /// In en, this message translates to:
  /// **'Show the map'**
  String get vendorMapShow;

  /// Home header: the toggle that switches the map back to the vendor list
  ///
  /// In en, this message translates to:
  /// **'Show the list'**
  String get vendorMapHide;

  /// Vendor map card: opens the vendor page. The card title is the shop name, so the button does not repeat it
  ///
  /// In en, this message translates to:
  /// **'View shop'**
  String get vendorMapOpenShop;

  /// Vendor map: overlay control that frames every pinned shop
  ///
  /// In en, this message translates to:
  /// **'Fit all'**
  String get vendorMapFitAll;

  /// Vendor map: overlay control that centres the map on the customer
  ///
  /// In en, this message translates to:
  /// **'My location'**
  String get vendorMapMyLocation;

  /// Menu row: names the add button for a screen reader and a long press. The row is one of many, so it carries the item, never a bare Add.
  ///
  /// In en, this message translates to:
  /// **'Add {item} to cart'**
  String itemAddNamed(String item);

  /// Menu row stepper: names the plus button, with the item it changes.
  ///
  /// In en, this message translates to:
  /// **'Add another {item}'**
  String itemAddAnotherNamed(String item);

  /// Menu row stepper: names the minus button, with the item it changes.
  ///
  /// In en, this message translates to:
  /// **'Remove one {item}'**
  String itemRemoveOneNamed(String item);

  /// Vendor page: names the cover back arrow for a screen reader and on a long press.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get backAction;

  /// Vendor card: when an open shop shuts, on a card that is not yet closing soon.
  ///
  /// In en, this message translates to:
  /// **'Closes {time}'**
  String vendorCardClosesAt(String time);

  /// Vendor card: an open shop whose shutters are close, from the closing_soon_minutes setting.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min left'**
  String vendorCardClosingSoon(String minutes);

  /// Vendor page info card, under the delivery time: the kitchen's prep time runs past the shop's closing time for this order. Information, not a warning - nothing is refused and the customer can order (Ali, 29 Dec 2026). Both numbers are the card read's own, never rounded.
  ///
  /// In en, this message translates to:
  /// **'This shop needs {prep, plural, one{1 minute} other{{prep} minutes}} and closes in {left, plural, one{1 minute} other{{left} minutes}}'**
  String vendorPrepPastClose(int prep, int left);

  /// Unit beside a weighed item's price: 45.00 EGP per kg.
  ///
  /// In en, this message translates to:
  /// **'per kg'**
  String get itemPerKilo;

  /// Heading above the amounts a shop sells a weighed item in.
  ///
  /// In en, this message translates to:
  /// **'How much?'**
  String get itemWeightTitle;

  /// An amount in grams. The number stays Western in both languages.
  ///
  /// In en, this message translates to:
  /// **'{value} g'**
  String weightGrams(String value);

  /// An amount in whole kilos.
  ///
  /// In en, this message translates to:
  /// **'{value} kg'**
  String weightKilograms(String value);

  /// A weighed item with no weight_options rows: nothing can be added until the shop sets them.
  ///
  /// In en, this message translates to:
  /// **'This shop has not set the amounts it sells this item in yet.'**
  String get itemWeightNoAmounts;

  /// A weighed line with no amount chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose how much you want first.'**
  String get itemWeightAmountRequired;

  /// An amount the shop does not sell.
  ///
  /// In en, this message translates to:
  /// **'This shop does not sell that amount. Pick one of the amounts shown.'**
  String get itemWeightAmountInvalid;

  /// A weighed item with no kilo price.
  ///
  /// In en, this message translates to:
  /// **'This shop has not set a price for this item yet.'**
  String get itemWeightPriceMissing;

  /// No description provided for @itemChooseAmount.
  ///
  /// In en, this message translates to:
  /// **'Choose amount'**
  String get itemChooseAmount;
}

class _CatalogLocalizationsDelegate
    extends LocalizationsDelegate<CatalogLocalizations> {
  const _CatalogLocalizationsDelegate();

  @override
  Future<CatalogLocalizations> load(Locale locale) {
    return SynchronousFuture<CatalogLocalizations>(
      lookupCatalogLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_CatalogLocalizationsDelegate old) => false;
}

CatalogLocalizations lookupCatalogLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return CatalogLocalizationsAr();
    case 'en':
      return CatalogLocalizationsEn();
  }

  throw FlutterError(
    'CatalogLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
