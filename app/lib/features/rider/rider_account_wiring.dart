import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:settings/settings.dart';
import 'package:url_launcher/url_launcher.dart';

import '../profile/profile_wiring.dart';
import 'rider_wiring.dart';

/// The rider's account screens (profile, online pill), wired to the backend.
///
/// Null on a build without a backend (no [riderOrders]): the home then has no
/// pill and keeps its sign out button, so no control is shown that cannot work.
RiderAccountServices? riderAccountServices(SettingsRepository settings) {
  if (riderOrders == null) return null;
  final dial = riderOpenLink;
  return RiderAccountServices(
    account: SupabaseRiderAccount.initialized(),
    // device preference first, then the profile, then the running app
    onLanguageSelected: (code) async {
      await settings.setLanguage(code);
      appLocale.value = Locale(code);
    },
    onCall: dial == null ? null : (phone) => dial(Uri(scheme: 'tel', path: phone)),
    onOpenLink: (link) =>
        launchUrl(link, mode: LaunchMode.externalApplication),
    // no version source is wired (no package_info_plus), so the line is hidden
  );
}
