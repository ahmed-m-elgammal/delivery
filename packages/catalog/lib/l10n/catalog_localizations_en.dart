// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'catalog_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class CatalogLocalizationsEn extends CatalogLocalizations {
  CatalogLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get deliverTo => 'Deliver to';

  @override
  String get chooseAddress => 'Choose address';

  @override
  String get searchHint => 'Search shops or products';

  @override
  String get openNowTitle => 'Open now near you';

  @override
  String get closedNowTitle => 'Closed now';

  @override
  String get openWhenLastCheckedTitle => 'Open when last checked';

  @override
  String get closedWhenLastCheckedTitle => 'Closed when last checked';

  @override
  String get statusOpen => 'Open';

  @override
  String get statusBusy => 'Busy';

  @override
  String get statusClosed => 'Closed';

  @override
  String get currencyEgp => 'EGP';

  @override
  String get navHome => 'Home';

  @override
  String get navOrders => 'Orders';

  @override
  String get navOrdersLive => 'An order is on its way';

  @override
  String get navProfile => 'Profile';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get loadError => 'Couldn\'t load. Please try again.';

  @override
  String get offlineError => 'You\'re offline. Check your connection.';

  @override
  String get retry => 'Try again';

  @override
  String vendorPageMeta(String etaRange, String fee, String currency) {
    return '$etaRange min · Delivery $fee $currency';
  }

  @override
  String vendorCardEta(Object etaRange) {
    return '$etaRange min';
  }

  @override
  String vendorCardOpensAt(Object time) {
    return 'Opens $time';
  }

  @override
  String vendorCardFee(Object fee, Object currency) {
    return 'Delivery $fee $currency';
  }

  @override
  String vendorCardMeta(Object etaRange, Object fee, Object currency) {
    return '$etaRange min · $fee $currency';
  }

  @override
  String vendorCardMetaDistance(
    Object etaRange,
    Object fee,
    Object currency,
    Object distance,
  ) {
    return '$etaRange min · $fee $currency · $distance km';
  }

  @override
  String vendorCardMetaDistanceM(
    String etaRange,
    String fee,
    String currency,
    String distance,
  ) {
    return '$etaRange min · $fee $currency · $distance m';
  }

  @override
  String homeStaleBanner(Object age) {
    return 'No signal. These shops are from $age ago - prices may have moved.';
  }

  @override
  String homeStaleAgeMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: 'a minute',
    );
    return '$_temp0';
  }

  @override
  String homeStaleAgeHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: 'an hour',
    );
    return '$_temp0';
  }

  @override
  String get vendorCardOwnRiders => 'Shop delivery';

  @override
  String get kindRestaurants => 'Restaurants';

  @override
  String get kindRestaurantsSubtitle => 'All restaurants';

  @override
  String get kindMarket => 'Market';

  @override
  String get kindMarketSubtitle => 'Groceries';

  @override
  String get kindPharmacy => 'Pharmacy';

  @override
  String get kindPharmacySubtitle => 'Health products';

  @override
  String get kindHomeFoodMade => 'Home Food Made';

  @override
  String vendorFeeValue(Object fee, Object currency) {
    return '$fee $currency';
  }

  @override
  String get vendorFeeCaption => 'Delivery fee';

  @override
  String get vendorTimeCaption => 'Delivery time';

  @override
  String get vendorFleetVendor => 'Delivered by the shop\'s riders';

  @override
  String get vendorFleetMarketak => 'Delivered by Marketak riders';

  @override
  String get pharmacyNoticeTitle => 'Health products only';

  @override
  String get pharmacyNoticeBody => 'No medicines are sold here.';

  @override
  String get menuAll => 'All';

  @override
  String get soldOut => 'Sold out';

  @override
  String cartBarLabel(
    int count,
    String countText,
    String total,
    String currency,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countText items',
      one: '$countText item',
    );
    return '$_temp0 · $total $currency';
  }

  @override
  String get viewCart => 'View cart';

  @override
  String get emptySectionTitle => 'Nothing in this section yet';

  @override
  String get emptyMenuTitle => 'This shop has nothing to order yet';

  @override
  String get emptySectionAction => 'Browse the whole menu';

  @override
  String get filterAll => 'All';

  @override
  String get guestProfileTitle => 'Sign in to see your profile';

  @override
  String get guestProfileMessage =>
      'Your addresses, orders and settings live here';

  @override
  String get signIn => 'Sign in';

  @override
  String get popularTitle => 'Popular near you';

  @override
  String get newVendorsTitle => 'New shops';

  @override
  String promoCodeSaved(Object code) {
    return 'Code $code saved. It will apply in your cart.';
  }

  @override
  String get offerCodeLabel => 'Promo code';

  @override
  String get offerUseCode => 'Use code';

  @override
  String get offerClose => 'Close';

  @override
  String get searchTitle => 'Search';

  @override
  String get searchDishesHint => 'Search a dish or a shop';

  @override
  String get searchRecentTitle => 'Recent';

  @override
  String get searchRecentClear => 'Clear';

  @override
  String get searchOpenNow => 'Open now';

  @override
  String get searchPromptTitle => 'Search for any dish';

  @override
  String get searchPromptMessage => 'Type a name or pick a category.';

  @override
  String get searchPromptWithoutCategories => 'Type a dish or shop name.';

  @override
  String get searchTypeAction => 'Type a search';

  @override
  String get searchAgain => 'Search again';

  @override
  String get searchNoResultsTitle => 'Nothing found';

  @override
  String get searchNoResultsMessage => 'Try another word or turn off Open now.';

  @override
  String get searchErrorTitle => 'Search is not working right now';

  @override
  String get searchErrorMessage => 'Check your connection and try again.';

  @override
  String get searchRetry => 'Try again';

  @override
  String get vendorNoAddress => 'Address not available';

  @override
  String get vendorAddressUnavailable => 'Address could not be loaded';

  @override
  String get vendorHoursTitle => 'Opening hours';

  @override
  String vendorHoursLine(String days, String windows) {
    return '$days: $windows';
  }

  @override
  String vendorDayRange(String from, String to) {
    return '$from - $to';
  }

  @override
  String vendorWindow(String opens, String closes) {
    return '$opens - $closes';
  }

  @override
  String get vendorWindowSeparator => ', ';

  @override
  String get vendorNextDay => ' (next day)';

  @override
  String get vendorAllDay => '24 hours';

  @override
  String vendorClosedUntil(String time) {
    return 'Closed today until $time';
  }

  @override
  String vendorClosedReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get timeAm => 'AM';

  @override
  String get timePm => 'PM';

  @override
  String get vendorDaySun => 'Sunday';

  @override
  String get vendorDayMon => 'Monday';

  @override
  String get vendorDayTue => 'Tuesday';

  @override
  String get vendorDayWed => 'Wednesday';

  @override
  String get vendorDayThu => 'Thursday';

  @override
  String get vendorDayFri => 'Friday';

  @override
  String get vendorDaySat => 'Saturday';

  @override
  String vendorClosedTomorrow(String time) {
    return 'Closed until tomorrow $time';
  }

  @override
  String vendorClosedOn(String day, String time) {
    return 'Closed until $day $time';
  }

  @override
  String vendorHoursTitleBranch(String branch) {
    return 'Opening hours · $branch';
  }

  @override
  String vendorClosedDays(String days) {
    return 'Closed: $days';
  }

  @override
  String get vendorDaySeparator => ', ';

  @override
  String get itemOptionsTitle => 'Options';

  @override
  String get itemChooseOne => 'Choose one';

  @override
  String itemChooseUpTo(int count) {
    return 'Choose up to $count';
  }

  @override
  String itemChooseAtLeast(int count) {
    return 'Choose $count';
  }

  @override
  String get itemOptional => 'Optional';

  @override
  String get itemRequired => 'Required';

  @override
  String get itemAddToCart => 'Add to cart';

  @override
  String get itemChooseOptions => 'Choose options';

  @override
  String itemPriceFrom(String amount, String currency) {
    return 'from $amount $currency';
  }

  @override
  String get itemQuantity => 'Quantity';

  @override
  String get itemPriceFailed => 'We could not price this just now. Try again.';

  @override
  String get itemUnavailable => 'Not available right now';

  @override
  String get itemPickOneFirst => 'Pick one to continue';

  @override
  String get itemSoldOutOption => 'Sold out';

  @override
  String itemOptionPrice(Object currency, Object price) {
    return '+$price $currency';
  }

  @override
  String get vendorMapTitle => 'Shops on the map';

  @override
  String get vendorMapOpenNow => 'Open now';

  @override
  String get vendorMapClosed => 'Closed';

  @override
  String vendorMapPrepMinutes(String minutes) {
    return '$minutes min';
  }

  @override
  String vendorMapDeliveryFee(String fee, String currency) {
    return 'Delivery $fee $currency';
  }

  @override
  String vendorMapDistance(String distance) {
    return '$distance km away';
  }

  @override
  String get vendorMapOffer => 'Offer';

  @override
  String get vendorMapFailed => 'The map could not load';

  @override
  String get vendorMapRetry => 'Try again';

  @override
  String get vendorMapOnTheList => 'All the shops are in the list';

  @override
  String get vendorMapShow => 'Show the map';

  @override
  String get vendorMapHide => 'Show the list';

  @override
  String get vendorMapOpenShop => 'View shop';

  @override
  String get vendorMapFitAll => 'Fit all';

  @override
  String get vendorMapMyLocation => 'My location';

  @override
  String itemAddNamed(String item) {
    return 'Add $item to cart';
  }

  @override
  String itemAddAnotherNamed(String item) {
    return 'Add another $item';
  }

  @override
  String itemRemoveOneNamed(String item) {
    return 'Remove one $item';
  }

  @override
  String get backAction => 'Back';

  @override
  String vendorCardClosesAt(String time) {
    return 'Closes $time';
  }

  @override
  String vendorCardClosingSoon(String minutes) {
    return '$minutes min left';
  }

  @override
  String vendorPrepPastClose(int prep, int left) {
    String _temp0 = intl.Intl.pluralLogic(
      prep,
      locale: localeName,
      other: '$prep minutes',
      one: '1 minute',
    );
    String _temp1 = intl.Intl.pluralLogic(
      left,
      locale: localeName,
      other: '$left minutes',
      one: '1 minute',
    );
    return 'This shop needs $_temp0 and closes in $_temp1';
  }

  @override
  String get itemPerKilo => 'per kg';

  @override
  String get itemWeightTitle => 'How much?';

  @override
  String weightGrams(String value) {
    return '$value g';
  }

  @override
  String weightKilograms(String value) {
    return '$value kg';
  }

  @override
  String get itemWeightNoAmounts =>
      'This shop has not set the amounts it sells this item in yet.';

  @override
  String get itemWeightAmountRequired => 'Choose how much you want first.';

  @override
  String get itemWeightAmountInvalid =>
      'This shop does not sell that amount. Pick one of the amounts shown.';

  @override
  String get itemWeightPriceMissing =>
      'This shop has not set a price for this item yet.';

  @override
  String get itemChooseAmount => 'Choose amount';
}
