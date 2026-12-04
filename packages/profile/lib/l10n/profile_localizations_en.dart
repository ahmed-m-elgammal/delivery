// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'profile_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class ProfileLocalizationsEn extends ProfileLocalizations {
  ProfileLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get addressesTitle => 'Saved addresses';

  @override
  String get addressesEmptyTitle => 'No saved addresses yet';

  @override
  String get addressesEmptyHint =>
      'You add an address the first time you check out.';

  @override
  String get addressNoLabel => 'Address';

  @override
  String get defaultBadge => 'Default';

  @override
  String get makeDefault => 'Use for orders';

  @override
  String get deleteAddress => 'Delete';

  @override
  String get deleteTitle => 'Delete this address?';

  @override
  String get deleteBody => 'Past orders keep their delivery address.';

  @override
  String get cancel => 'Cancel';

  @override
  String get loadError => 'We could not load your addresses.';

  @override
  String get actionFailed => 'That did not go through. Try again.';
}
