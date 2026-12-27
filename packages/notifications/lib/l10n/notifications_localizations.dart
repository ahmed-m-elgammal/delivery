import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'notifications_localizations_ar.dart';
import 'notifications_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of NotificationsLocalizations
/// returned by `NotificationsLocalizations.of(context)`.
///
/// Applications need to include `NotificationsLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/notifications_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: NotificationsLocalizations.localizationsDelegates,
///   supportedLocales: NotificationsLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the NotificationsLocalizations.supportedLocales
/// property.
abstract class NotificationsLocalizations {
  NotificationsLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static NotificationsLocalizations of(BuildContext context) {
    return Localizations.of<NotificationsLocalizations>(
      context,
      NotificationsLocalizations,
    )!;
  }

  static const LocalizationsDelegate<NotificationsLocalizations> delegate =
      _NotificationsLocalizationsDelegate();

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

  /// Title of every order status push.
  ///
  /// In en, this message translates to:
  /// **'Your order'**
  String get pushTitleOrder;

  /// Push body when the order is placed.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get pushStatusPlaced;

  /// Push body when a vendor accepts.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get pushStatusAccepted;

  /// Push body while the vendor prepares it.
  ///
  /// In en, this message translates to:
  /// **'Being prepared'**
  String get pushStatusPreparing;

  /// Push body when the order is ready.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get pushStatusReady;

  /// Push body when the rider has the order.
  ///
  /// In en, this message translates to:
  /// **'Picked up'**
  String get pushStatusPickedUp;

  /// Push body when the order is on its way.
  ///
  /// In en, this message translates to:
  /// **'On the way'**
  String get pushStatusOnTheWay;

  /// Push body when the order is delivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get pushStatusDelivered;

  /// Push body when the order is cancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get pushStatusCancelled;

  /// Push body when a vendor rejects.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get pushStatusRejected;

  /// Push body for a pickup order that is ready.
  ///
  /// In en, this message translates to:
  /// **'Ready for pickup'**
  String get pushStatusReadyForPickup;

  /// Push body when one bag of a multi-vendor order is delivered and the rest is still on its way.
  ///
  /// In en, this message translates to:
  /// **'Part of the order has arrived'**
  String get pushStatusPartDelivered;

  /// Push body when a pickup order is collected.
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get pushStatusCollected;

  /// Push body for a status with no specific line.
  ///
  /// In en, this message translates to:
  /// **'New update'**
  String get pushStatusUpdated;

  /// Push body telling the rider a second bag of an order he already carries is ready.
  ///
  /// In en, this message translates to:
  /// **'Another bag is ready on the same order'**
  String get pushStatusRiderSecondBag;

  /// Push body telling the rider an order has been assigned to him (0149).
  ///
  /// In en, this message translates to:
  /// **'A new order is yours'**
  String get pushStatusRiderAssigned;

  /// Push body telling the rider the bag he carries is packed and waiting (0149).
  ///
  /// In en, this message translates to:
  /// **'The food is ready for pickup'**
  String get pushStatusRiderReady;

  /// Push body telling the rider the bag on his name is on hold, so he does not ride to a shop that will not hand it over (0314).
  ///
  /// In en, this message translates to:
  /// **'On hold for now, do not ride to the shop yet'**
  String get pushStatusRiderHeld;

  /// A free rider hears that an order is waiting for one.
  ///
  /// In en, this message translates to:
  /// **'New order nearby'**
  String get pushTitleNewOrder;

  /// The line under it. Keys only: the phone renders both.
  ///
  /// In en, this message translates to:
  /// **'Tap to see it and take it'**
  String get pushBodyNewOrder;

  /// Sheet title on the rider side. It names what the permission is for and promises nothing (5.1.1(iv)).
  ///
  /// In en, this message translates to:
  /// **'Order updates'**
  String get riderPushPromptTitle;

  /// Sheet body for the rider side: why the app asks, and that the answer can be changed later.
  ///
  /// In en, this message translates to:
  /// **'Marketak asks for notifications so it can tell you when a second bag lands on an order you are carrying. You can change this any time in your phone\'s settings.'**
  String get riderPushPromptBody;

  /// Sheet title before the system prompt: what the permission is for, not a pitch for it.
  ///
  /// In en, this message translates to:
  /// **'Order updates'**
  String get pushPromptTitle;

  /// Sheet body: why the app asks, and that the answer can be changed later.
  ///
  /// In en, this message translates to:
  /// **'Marketak asks for notifications so it can tell you when your order is accepted, on the way and delivered. You can change this any time in your phone\'s settings.'**
  String get pushPromptBody;

  /// The sheet's only button. It goes on to the system prompt; it does not ask for the grant itself, so it names no permission and promises nothing (5.1.1(iv)).
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get pushPromptAllow;
}

class _NotificationsLocalizationsDelegate
    extends LocalizationsDelegate<NotificationsLocalizations> {
  const _NotificationsLocalizationsDelegate();

  @override
  Future<NotificationsLocalizations> load(Locale locale) {
    return SynchronousFuture<NotificationsLocalizations>(
      lookupNotificationsLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_NotificationsLocalizationsDelegate old) => false;
}

NotificationsLocalizations lookupNotificationsLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return NotificationsLocalizationsAr();
    case 'en':
      return NotificationsLocalizationsEn();
  }

  throw FlutterError(
    'NotificationsLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
