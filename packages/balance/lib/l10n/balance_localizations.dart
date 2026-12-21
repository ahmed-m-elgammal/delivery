import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'balance_localizations_ar.dart';
import 'balance_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of BalanceLocalizations
/// returned by `BalanceLocalizations.of(context)`.
///
/// Applications need to include `BalanceLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/balance_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: BalanceLocalizations.localizationsDelegates,
///   supportedLocales: BalanceLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the BalanceLocalizations.supportedLocales
/// property.
abstract class BalanceLocalizations {
  BalanceLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static BalanceLocalizations of(BuildContext context) {
    return Localizations.of<BalanceLocalizations>(
      context,
      BalanceLocalizations,
    )!;
  }

  static const LocalizationsDelegate<BalanceLocalizations> delegate =
      _BalanceLocalizationsDelegate();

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

  /// No description provided for @balanceTitle.
  ///
  /// In en, this message translates to:
  /// **'My balance'**
  String get balanceTitle;

  /// No description provided for @balanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Money refunded to you from orders you paid for'**
  String get balanceSubtitle;

  /// No description provided for @balanceEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing in your balance yet'**
  String get balanceEmptyTitle;

  /// No description provided for @balanceEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'When an order you paid for is cancelled or refused, the money comes here.'**
  String get balanceEmptyBody;

  /// No description provided for @balanceLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not read your balance'**
  String get balanceLoadError;

  /// No description provided for @balanceRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get balanceRetry;

  /// No description provided for @withdrawButton.
  ///
  /// In en, this message translates to:
  /// **'Send it to my Vodafone Cash'**
  String get withdrawButton;

  /// No description provided for @withdrawPromise.
  ///
  /// In en, this message translates to:
  /// **'Arrives in 24 to 48 hours'**
  String get withdrawPromise;

  /// No description provided for @withdrawTitle.
  ///
  /// In en, this message translates to:
  /// **'Send it to your Vodafone Cash'**
  String get withdrawTitle;

  /// No description provided for @withdrawAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get withdrawAmountLabel;

  /// No description provided for @withdrawNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Vodafone Cash number'**
  String get withdrawNumberLabel;

  /// No description provided for @withdrawNumberHint.
  ///
  /// In en, this message translates to:
  /// **'11 digits, the number the money goes to'**
  String get withdrawNumberHint;

  /// No description provided for @withdrawBadAmount.
  ///
  /// In en, this message translates to:
  /// **'Type the amount in numbers, like 45 or 45.50'**
  String get withdrawBadAmount;

  /// No description provided for @entryWithdrawalOnItsWay.
  ///
  /// In en, this message translates to:
  /// **'On its way to your wallet'**
  String get entryWithdrawalOnItsWay;

  /// No description provided for @withdrawSubmit.
  ///
  /// In en, this message translates to:
  /// **'Send the request'**
  String get withdrawSubmit;

  /// No description provided for @withdrawCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get withdrawCancel;

  /// No description provided for @withdrawWholeBalance.
  ///
  /// In en, this message translates to:
  /// **'All of it ({amount})'**
  String withdrawWholeBalance(Object amount);

  /// No description provided for @withdrawDone.
  ///
  /// In en, this message translates to:
  /// **'Request sent. The money arrives in 24 to 48 hours.'**
  String get withdrawDone;

  /// No description provided for @withdrawFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send the request'**
  String get withdrawFailed;

  /// No description provided for @withdrawTooMuch.
  ///
  /// In en, this message translates to:
  /// **'That is more than your balance'**
  String get withdrawTooMuch;

  /// No description provided for @withdrawBadNumber.
  ///
  /// In en, this message translates to:
  /// **'That is not a wallet number'**
  String get withdrawBadNumber;

  /// No description provided for @pendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Your request is on its way'**
  String get pendingTitle;

  /// No description provided for @pendingBody.
  ///
  /// In en, this message translates to:
  /// **'{amount} to {number}, asked {date}'**
  String pendingBody(Object amount, Object date, Object number);

  /// No description provided for @entryRefundOrder.
  ///
  /// In en, this message translates to:
  /// **'Refund for order {code}'**
  String entryRefundOrder(Object code);

  /// No description provided for @entryRefundMessage.
  ///
  /// In en, this message translates to:
  /// **'Refund of a transfer'**
  String get entryRefundMessage;

  /// No description provided for @entryOrderPayment.
  ///
  /// In en, this message translates to:
  /// **'Paid for order {code}'**
  String entryOrderPayment(Object code);

  /// No description provided for @entryWithdrawalRequested.
  ///
  /// In en, this message translates to:
  /// **'Sent back to your wallet'**
  String get entryWithdrawalRequested;

  /// No description provided for @entryWithdrawalCancelled.
  ///
  /// In en, this message translates to:
  /// **'A request that could not be sent came back'**
  String get entryWithdrawalCancelled;

  /// No description provided for @entryAdminCredit.
  ///
  /// In en, this message translates to:
  /// **'Added by Marketak'**
  String get entryAdminCredit;

  /// No description provided for @profileRowTitle.
  ///
  /// In en, this message translates to:
  /// **'My balance'**
  String get profileRowTitle;

  /// No description provided for @profileRowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{amount} to spend or take back'**
  String profileRowSubtitle(Object amount);

  /// No description provided for @currencyLabel.
  ///
  /// In en, this message translates to:
  /// **'EGP'**
  String get currencyLabel;

  /// Amount with currency label (same pattern as orders and cart).
  ///
  /// In en, this message translates to:
  /// **'{amount} {currency}'**
  String moneyAmount(String amount, String currency);

  /// No description provided for @balanceStale.
  ///
  /// In en, this message translates to:
  /// **'This may be out of date. Pull down to refresh.'**
  String get balanceStale;
}

class _BalanceLocalizationsDelegate
    extends LocalizationsDelegate<BalanceLocalizations> {
  const _BalanceLocalizationsDelegate();

  @override
  Future<BalanceLocalizations> load(Locale locale) {
    return SynchronousFuture<BalanceLocalizations>(
      lookupBalanceLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_BalanceLocalizationsDelegate old) => false;
}

BalanceLocalizations lookupBalanceLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return BalanceLocalizationsAr();
    case 'en':
      return BalanceLocalizationsEn();
  }

  throw FlutterError(
    'BalanceLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
