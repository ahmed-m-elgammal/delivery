// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'rider_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class RiderLocalizationsEn extends RiderLocalizations {
  RiderLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get riderRequestCooldown =>
      'You can ask again a day after the team\'s answer';

  @override
  String get riderRequestCodeLabel => 'Access code';

  @override
  String get riderRequestCodeSection => 'Have a code?';

  @override
  String get riderRequestCodeSubmit => 'Use code';

  @override
  String get riderRequestCodeUnusable =>
      'This code didn\'t work. Check it with the team.';

  @override
  String get riderRequestNotEligible =>
      'Your rider access is off. Contact support to turn it back on';

  @override
  String get riderRequestRejectedCode =>
      'Your request was turned down, and a code can\'t change that. Ask again or talk to the team.';

  @override
  String get riderRequestRefresh => 'Check again';

  @override
  String get riderAccountEntry => 'Account';

  @override
  String get riderAccountLoadError =>
      'We couldn\'t load your account. Try again';

  @override
  String get riderActionDelivered => 'Mark as delivered';

  @override
  String get riderActionOnTheWay => 'Mark as on the way';

  @override
  String get riderActionPickedUp => 'Mark as picked up';

  @override
  String riderAmountEgp(String amount) {
    return '$amount EGP';
  }

  @override
  String get riderAccessOff => 'Your rider access is off';

  @override
  String get riderBackAction => 'Back';

  @override
  String get riderCallBranch => 'Call branch';

  @override
  String get riderCallCustomer => 'Call customer';

  @override
  String get riderCallSupport => 'Call support';

  @override
  String get riderCancel => 'Cancel';

  @override
  String get riderCashToCollect => 'You collect from the customer';

  @override
  String get riderCheckingAccount => 'Checking your account';

  @override
  String get riderConfirm => 'Confirm';

  @override
  String get riderCustomerSection => 'Deliver to';

  @override
  String get riderDeleteBlockCash =>
      'If you have cash from deliveries, hand it in before we close your account';

  @override
  String get riderDeleteBlockOrder =>
      'If you have an order in progress, finish it first';

  @override
  String get riderDeleteBlockTeam =>
      'Your request goes to the team. Your account keeps working until they confirm';

  @override
  String get riderDeleteNo => 'No, leave it';

  @override
  String get riderDeleteRow => 'Request account deletion';

  @override
  String get riderDeleteRowSent => 'Deletion request sent';

  @override
  String get riderDeleteSend => 'Send request';

  @override
  String get riderDeleteSentNoPhone => 'Request sent. We\'ll be in touch.';

  @override
  String riderDeleteSentPhone(String phone) {
    return 'Request sent. We\'ll call you on $phone.';
  }

  @override
  String get riderDeleteTitle => 'Request account deletion';

  @override
  String riderDeliveredConfirmBody(String amount) {
    return 'Only confirm once you handed over the order and took $amount. This can\'t be undone.';
  }

  @override
  String riderDeliveredConfirmBodyFeeOpen(String food, String fee) {
    return 'Only confirm once you handed over the order and took $food for the food. Take the delivery fee $fee too, unless it was already collected on this order. This can\'t be undone.';
  }

  @override
  String get riderDeliveredConfirmTitle => 'Delivered?';

  @override
  String riderDeliveryFee(String amount) {
    return 'Delivery fee to the company $amount';
  }

  @override
  String get riderDeliveryFeeCollected =>
      'The delivery fee was already collected on this order.';

  @override
  String get riderDeliveryFeeNote =>
      'Not your money. You collect it once per order.';

  @override
  String get riderDirections => 'Directions';

  @override
  String riderMoneySince(String day) {
    return 'Since $day';
  }

  @override
  String get riderMoneyToday => 'Today';

  @override
  String get riderMoneyTodaySoFar => 'Today so far';

  @override
  String get riderDoneColCollected => 'Collected';

  @override
  String get riderDoneColEarned => 'Earned';

  @override
  String get riderDoneColOwes => 'Owes';

  @override
  String get riderDoneCurrency => 'EGP';

  @override
  String get riderDoneEmpty => 'No entries yet';

  @override
  String get riderDoneError => 'Couldn\'t load. Try again';

  @override
  String get riderDoneMoreFailed => 'Couldn\'t load older entries.';

  @override
  String get riderDoneNetSupport => 'Call support';

  @override
  String get riderDoneOlder => 'See older';

  @override
  String get riderDoneRetry => 'Try again';

  @override
  String get riderDoneRowCollected => 'Collected';

  @override
  String get riderDoneRowEarning => 'Credited';

  @override
  String get riderDoneRowOther => 'Other entry';

  @override
  String get riderDoneRowPayout => 'Paid out';

  @override
  String get riderDoneRowSettlement => 'Handed in';

  @override
  String get riderDoneSignOwe => 'You owe the company';

  @override
  String get riderDoneSignOwed => 'The company owes you';

  @override
  String get riderDoneSignZero => 'You\'re square';

  @override
  String get riderDoneTabDone => 'Money';

  @override
  String get riderDoneTabHistory => 'History';

  @override
  String get riderDoneTabNow => 'Live';

  @override
  String get riderDoneTitle => 'My money';

  @override
  String riderDoneWhen(String day, String time) {
    return '$day at $time';
  }

  @override
  String riderDoorFlat(String flat) {
    return 'Flat $flat';
  }

  @override
  String riderDoorFloor(String floor) {
    return 'Floor $floor';
  }

  @override
  String riderDoorLandmark(String landmark) {
    return 'Landmark: $landmark';
  }

  @override
  String get riderDoorNote => 'Customer\'s note';

  @override
  String get riderDropAction => 'Can\'t take it';

  @override
  String get riderDropBody =>
      'It goes back to the pool for another rider. Once you have picked the food up you cannot hand it back, so call support instead.';

  @override
  String get riderDropCallSupport => 'Call support to hand this order back.';

  @override
  String get riderDropConfirm => 'Hand it back';

  @override
  String get riderDropStay => 'Keep it';

  @override
  String get riderDropTitle => 'Hand this order back?';

  @override
  String riderDurationAnd(String first, String second) {
    return '$first and $second';
  }

  @override
  String riderDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String riderDurationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String riderFeeWithFirst(String amount) {
    return 'Delivery fee to the company $amount, collected with the first part delivered.';
  }

  @override
  String get riderFindAddress => 'Find address';

  @override
  String get riderLocationDenied =>
      'Location is off, so orders can\'t be sorted by who\'s nearest. Turn it on in your phone\'s settings';

  @override
  String get riderLocationOpenSettings => 'Open settings';

  @override
  String get riderLocationSharing => 'Sharing your location';

  @override
  String get riderLocationSharingOpen =>
      'Sharing your location while the app is open';

  @override
  String get riderLocationSheetBody =>
      'While you\'re online and the app is open, we send your position to the team. That\'s how the list puts the nearest orders first, and how the team knows who\'s out. It stops when you go offline. You can change this any time in your phone\'s settings';

  @override
  String get riderLocationSheetContinue => 'Continue';

  @override
  String get riderLocationSheetTitle => 'Share your location while you work';

  @override
  String get riderNoPinCall =>
      'No map point for this address. Call the customer when you arrive.';

  @override
  String get riderFoodCash => 'Food cash';

  @override
  String riderFoodLine(Object amount) {
    return 'Food $amount';
  }

  @override
  String get riderGoOffline => 'Go offline';

  @override
  String get riderHelpAction => 'Get help';

  @override
  String get riderHistoryEmpty => 'Nothing finished yet';

  @override
  String get riderHistoryTitle => 'History';

  @override
  String get riderHomeEmptyMessage =>
      'When your market assigns you an order, it shows up here.';

  @override
  String get riderHomeEmptyTitle => 'No orders assigned';

  @override
  String get riderHomeTitle => 'Orders';

  @override
  String riderItemLine(String quantity, String name) {
    return '$quantity × $name';
  }

  @override
  String get riderItemsSection => 'Items';

  @override
  String riderItemWeightGrams(String value) {
    return '$value g';
  }

  @override
  String riderItemWeightKilograms(String value) {
    return '$value kg';
  }

  @override
  String riderJobPickups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pickups',
      one: '1 pickup',
    );
    return '$_temp0';
  }

  @override
  String riderJobPickupsAgo(String pickups, String ago) {
    return '$pickups · $ago';
  }

  @override
  String riderScheduledFor(String time) {
    return 'Scheduled for $time';
  }

  @override
  String get riderLanguageArabic => 'العربية';

  @override
  String get riderLanguageEnglish => 'English';

  @override
  String get riderLanguageSection => 'Language';

  @override
  String get riderLoadError => 'We couldn\'t load your orders.';

  @override
  String get riderLogOut => 'Log out';

  @override
  String get riderLogOutBlocked =>
      'You have an order in progress. Finish it first.';

  @override
  String get riderLogOutBody => 'You won\'t get orders';

  @override
  String get riderLogOutConfirm => 'Log out';

  @override
  String get riderLogOutStay => 'Stay';

  @override
  String get riderLogOutTitle => 'Log out?';

  @override
  String get riderModeHint => 'Open your rider app';

  @override
  String get riderModeLabel => 'Rider mode';

  @override
  String get riderNotARiderAction => 'Sign out';

  @override
  String get riderNotARiderContact => 'Contact support';

  @override
  String get riderNotARiderMessage => 'Ask the team to turn it back on';

  @override
  String get riderNotificationsBlockedHint =>
      'Notifications are off in the phone\'s settings';

  @override
  String get riderNotificationsHint =>
      'We will tell you when something new happens on an order you carry';

  @override
  String get riderNotificationsLabel => 'Order notifications';

  @override
  String get riderNotificationsSection => 'Notifications';

  @override
  String get riderOffline => 'Offline';

  @override
  String get riderOfflineBody =>
      'You won\'t get new orders. Location sharing stops too';

  @override
  String get riderOfflineTitle => 'Go offline?';

  @override
  String get riderOk => 'OK';

  @override
  String get riderOnline => 'Online';

  @override
  String get riderOrderNote => 'Order note';

  @override
  String riderOrderNumber(String number) {
    return 'Order $number';
  }

  @override
  String get riderPoolAtCap =>
      'Finish your current delivery first. You can take another when it is done.';

  @override
  String get riderPoolCash => 'You collect';

  @override
  String get riderPoolClaim => 'Take this order';

  @override
  String get riderPoolClaiming => 'Taking it...';

  @override
  String riderPoolDistance(int metres) {
    return '$metres m away';
  }

  @override
  String riderPoolDistanceKm(String km) {
    return '$km km away';
  }

  @override
  String get riderPoolEmpty =>
      'No orders waiting right now. New ones appear here.';

  @override
  String get riderPoolFailed => 'Couldn\'t take the order. Try again.';

  @override
  String riderPoolFeeIncluded(String amount) {
    return 'Includes $amount delivery fee to the company';
  }

  @override
  String riderPoolItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get riderPoolNoPrep => 'Nothing to prepare, collect it now';

  @override
  String get riderPoolOffline => 'Start a shift to see open orders';

  @override
  String riderPoolOpen(int count) {
    return '$count open';
  }

  @override
  String get riderPoolTaken => 'Another rider took this order.';

  @override
  String get riderPoolTitle => 'Open orders';

  @override
  String get riderPoolVendorRider =>
      'Your vendor\'s orders come through your vendor, not this list.';

  @override
  String get riderPresenceUnknown =>
      'Couldn\'t check your status. Tap to try again';

  @override
  String get riderProfileTitle => 'My account';

  @override
  String riderReadyAgo(String duration) {
    return 'Ready $duration ago';
  }

  @override
  String get riderReadyJustNow => 'Ready just now';

  @override
  String get riderReadyUnknown => 'Ready time unknown';

  @override
  String get riderRefusedActivePart =>
      'You can\'t go offline while you have an unfinished order.';

  @override
  String get riderRefusedCashUnsettled =>
      'You have cash from deliveries. Hand it in first.';

  @override
  String get riderRefusedDeleteActivePart =>
      'You can\'t ask to delete your account while you have an unfinished order.';

  @override
  String get riderRefusedNoRiderRow =>
      'Your account isn\'t set up as a rider yet.';

  @override
  String get riderRefusedNoRiderRowSupport =>
      'Your account isn\'t set up as a rider yet. Call support.';

  @override
  String get riderReportAction => 'Report a problem';

  @override
  String get riderReportBody =>
      'Pick what happened and we\'ll send it to support with the order.';

  @override
  String get riderReportTitle => 'What\'s wrong?';

  @override
  String get riderRequestAddPhone => 'Add your phone number';

  @override
  String get riderRequestAskAgain => 'Ask again';

  @override
  String get riderRequestBulletCash =>
      'You collect cash at the door and hand it in';

  @override
  String get riderRequestBulletPick =>
      'You pick the orders you take from the open list';

  @override
  String get riderRequestBulletShift =>
      'You start a shift when you\'re ready and finish it when you want';

  @override
  String get riderRequestCancel => 'Cancel request';

  @override
  String get riderRequestCancelBody => 'You can send it again any time';

  @override
  String get riderRequestCancelTitle => 'Cancel your request?';

  @override
  String riderRequestDecidedOn(String date) {
    return 'Decided $date';
  }

  @override
  String get riderRequestLoadError => 'Couldn\'t load your request';

  @override
  String get riderRequestLoadErrorHint =>
      'Check your connection and try again.';

  @override
  String get riderRequestNotApproved => 'Not approved this time';

  @override
  String get riderRequestPendingBody =>
      'The team reviews every request. We\'ll tell you when it\'s decided';

  @override
  String get riderRequestPendingTitle => 'Your request is with the team';

  @override
  String get riderRequestPhoneNeeded =>
      'We need a phone number to call you about your request';

  @override
  String get riderRequestRejectedBody =>
      'If something changes, you can ask again';

  @override
  String get riderRequestRejectedTitle => 'Your request wasn\'t approved';

  @override
  String get riderRequestRevokedBody =>
      'Only the team can turn it back on. Contact support';

  @override
  String get riderRequestRowHint => 'Deliver orders in your city';

  @override
  String get riderRequestRowTitle => 'Deliver with Marketak';

  @override
  String get riderRequestSend => 'Send request';

  @override
  String get riderRequestSendFailed => 'Didn\'t send. Try again';

  @override
  String riderRequestSentOn(String date) {
    return 'Sent $date';
  }

  @override
  String get riderRequestSentWaiting => 'Request sent, waiting for review';

  @override
  String get riderRetry => 'Try again';

  @override
  String get riderSectionAccount => 'Account';

  @override
  String get riderSectionSupport => 'Support';

  @override
  String get riderShiftAlreadyOpen => 'You\'re already on a shift';

  @override
  String get riderShiftCollected => 'Collected';

  @override
  String get riderShiftDeliveries => 'Deliveries';

  @override
  String get riderShiftEarned => 'Earned';

  @override
  String get riderShiftEnd => 'End shift';

  @override
  String get riderShiftEndActivePart =>
      'You can\'t end your shift while you have an unfinished order.';

  @override
  String riderShiftEndBody(String cash) {
    return 'You collected $cash in cash on this shift. Hand it in when the team settles with you';
  }

  @override
  String get riderShiftEndTitle => 'End your shift?';

  @override
  String riderShiftEndedAt(String time) {
    return 'Shift ended $time';
  }

  @override
  String riderShiftEndedCash(String cash) {
    return 'Shift ended. Cash you collected: $cash';
  }

  @override
  String get riderShiftError => 'We couldn\'t load your shift. Try again';

  @override
  String get riderShiftNotOn => 'Not on shift';

  @override
  String get riderShiftNotOpen => 'You\'re not on a shift';

  @override
  String get riderShiftNotYours => 'That shift isn\'t yours';

  @override
  String get riderShiftOpenMoney => 'Open my money';

  @override
  String riderShiftPaidOut(String cash) {
    return 'Settled. Marketak paid you $cash';
  }

  @override
  String riderShiftRange(String start, String duration) {
    return '$start to now, $duration';
  }

  @override
  String riderShiftSettled(String cash) {
    return 'Settled. You handed in $cash';
  }

  @override
  String riderShiftSince(String time) {
    return 'On shift since $time';
  }

  @override
  String get riderShiftStart => 'Start shift';

  @override
  String get riderShiftStay => 'Stay on shift';

  @override
  String get riderShiftTitle => 'This shift';

  @override
  String get riderShopAsCustomer => 'Shop as a customer';

  @override
  String get riderSignOut => 'Sign out';

  @override
  String get riderSignedOutAction => 'Sign in';

  @override
  String get riderSignedOutMessage => 'Sign in again to see your orders.';

  @override
  String get riderSignedOutTitle => 'You\'re signed out';

  @override
  String get riderStaleNotice =>
      'Couldn\'t refresh. The times below may be out of date.';

  @override
  String get riderStatusAccepted => 'Ready to collect';

  @override
  String get riderStatusCancelled => 'Cancelled';

  @override
  String get riderStatusDelivered => 'Delivered';

  @override
  String get riderStatusOnTheWay => 'On the way';

  @override
  String get riderStatusOther => 'In progress';

  @override
  String get riderStatusPickedUp => 'Picked up';

  @override
  String get riderStatusReady => 'Ready for pickup';

  @override
  String get riderStatusRejected => 'Rejected';

  @override
  String get riderStayOnline => 'No, stay online';

  @override
  String get riderStepDelivered => 'Delivered';

  @override
  String get riderStepFailed => 'Couldn\'t save that step. Try again.';

  @override
  String get riderStepNotYours => 'This order isn\'t yours any more.';

  @override
  String get riderStepPickedUp => 'Picked up';

  @override
  String get riderStepToRestaurant => 'To restaurant';

  @override
  String get riderStepWrong =>
      'This order moved on already. Go back and refresh your list.';

  @override
  String get riderSwipeDelivered => 'Swipe to confirm delivery';

  @override
  String get riderSwipeOnTheWay => 'Swipe: I\'m on the way';

  @override
  String get riderSwipePickedUp => 'Swipe to confirm pickup';

  @override
  String get riderTakeBreak => 'Yes, take a break';

  @override
  String get riderTryAgain => 'Try again';

  @override
  String get riderUnfinishedHidden =>
      'One of your orders isn\'t in the list. Call support.';

  @override
  String get riderUnfinishedHiddenNoSupport =>
      'One of your orders isn\'t in the list.';

  @override
  String get riderVendorSection => 'Pick up from';

  @override
  String riderVersion(String version) {
    return 'Version $version';
  }

  @override
  String get riderWhatsapp => 'WhatsApp';

  @override
  String get riderWriteFailed => 'Didn\'t change. Try again.';

  @override
  String get riderRefuseAction => 'Customer refused the order';

  @override
  String get riderRefuseTitle => 'Why did the customer refuse?';

  @override
  String get riderRefuseBody =>
      'This ends the order for this bag and records it against the customer. It is not charged to you.';

  @override
  String get riderRefuseConfirmTitle => 'Record that the customer refused?';

  @override
  String riderRefuseConfirmBody(String reason) {
    return 'Reason: $reason. The order ends here, you can end your shift or take the next one. This cannot be undone.';
  }

  @override
  String get riderRefuseKeep => 'Not now';

  @override
  String get riderRefuseConfirm => 'Yes, record it';

  @override
  String get riderRefuseAlreadyRecorded =>
      'A refusal is already recorded on this order.';

  @override
  String get riderRefuseNotAllowed =>
      'That reason cannot be recorded from here.';

  @override
  String get riderStatusRefused => 'Refused';

  @override
  String get riderRefuseWrongItem => 'Wrong item';

  @override
  String get riderRefuseMissingItem => 'An item is missing';

  @override
  String get riderRefuseDamaged => 'The food is damaged';

  @override
  String get riderRefuseColdOrNotAsDescribed => 'Cold, or not as described';

  @override
  String get riderRefuseLatePastPromise => 'Late past the promised time';

  @override
  String get riderRefuseChangedMind => 'The customer changed their mind';

  @override
  String get riderRefuseNoAnswer => 'No answer at the door';

  @override
  String get riderRefuseWrongAddress => 'Wrong address';

  @override
  String get riderRefuseRiderNeverArrived => 'I never arrived';

  @override
  String get riderMapSection => 'On the map';

  @override
  String get riderMapPickupPin => 'Pickup';

  @override
  String get riderMapDropPin => 'Drop-off';

  @override
  String get riderMapNoPickup =>
      'The shop has no map point, so the map can\'t show both ends. Its address below still opens in your maps app.';

  @override
  String get riderMapNoDrop =>
      'The customer has no map point, so the map can\'t show both ends. The address below still opens in your maps app.';

  @override
  String get riderMapNoPoints =>
      'Neither stop has a map point, so there is nothing to put on a map. The addresses below still open in your maps app.';

  @override
  String get riderMapUncovered => 'The map doesn\'t cover these two places.';

  @override
  String get riderMapUncoveredHint =>
      'The addresses below still open in your maps app.';

  @override
  String get riderMapFailed => 'The map didn\'t load.';

  @override
  String get riderMapFailedDetail => 'That\'s usually a connection problem.';

  @override
  String get riderMapRetry => 'Try again';
}
