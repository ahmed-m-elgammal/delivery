import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';
import '../domain/rider_notifications.dart';
import 'rider_account_row.dart';
import 'rider_notifications_row.dart';
import 'rider_profile_footer.dart';
import 'rider_profile_identity.dart';
import 'rider_section.dart';

/// The account screen once its data is in: the person, the language the app
/// speaks, the way to support, and the session. Binding only, so the screen
/// above it keeps the reads and the dialogs and nothing here decides anything.
class RiderProfileBody extends StatelessWidget {
  const RiderProfileBody({
    required this.profile,
    required this.locale,
    required this.stale,
    required this.support,
    required this.canCall,
    required this.canWhatsapp,
    required this.versionLabel,
    this.notifications,
    required this.onPickLanguage,
    required this.onCall,
    required this.onWhatsApp,
    required this.onLogOut,
    required this.onDelete,
    super.key,
  });

  final RiderProfile profile;
  final String locale;
  final bool stale;
  final RiderSupport support;
  final bool canCall;
  final bool canWhatsapp;
  final String? versionLabel;

  /// The phone's notifications; null (a build with no push) hides the switch.
  final RiderNotifications? notifications;
  final ValueChanged<String> onPickLanguage;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;
  final VoidCallback onLogOut;
  final VoidCallback onDelete;

  /// Support, when there is a way to reach it: a row exists only with a number
  /// behind it and a way to open it, so nothing looks live and does nothing.
  Widget? _support(RiderLocalizations l10n) {
    final rows = <Widget>[
      if (canCall)
        RiderAccountRow(
          icon: Icons.call_rounded,
          label: l10n.riderCallSupport,
          onTap: onCall,
        ),
      if (canWhatsapp)
        RiderAccountRow(
          icon: Icons.chat_rounded,
          label: l10n.riderWhatsapp,
          onTap: onWhatsApp,
        ),
    ];
    if (rows.isEmpty) return null;
    return RiderSection(
      title: l10n.riderSectionSupport,
      icon: Icons.support_agent_rounded,
      rows: rows,
    );
  }

  /// Each language written in itself, so a rider who cannot read the screen he
  /// is on still finds his own. The tick follows the running locale, not a
  /// stored default, so the row and the screen can never disagree.
  Widget _languages(RiderLocalizations l10n) => RiderSection(
    title: l10n.riderLanguageSection,
    icon: Icons.translate_rounded,
    rows: [
      for (final (code, label) in [
        ('ar', l10n.riderLanguageArabic),
        ('en', l10n.riderLanguageEnglish),
      ])
        RiderAccountRow(
          label: label,
          selected: code == locale,
          onTap: () => onPickLanguage(code),
          trailing: code == locale
              ? const Icon(Icons.check_rounded, color: AppColors.primary)
              : null,
        ),
    ],
  );

  /// Order notifications, when there is something to switch: the switch is the
  /// ask a rider who never opened the customer side never got.
  Widget? _notifications(RiderLocalizations l10n) {
    final seam = notifications;
    if (seam == null) return null;
    return RiderSection(
      title: l10n.riderNotificationsSection,
      icon: Icons.notifications_rounded,
      rows: [RiderNotificationsRow(notifications: seam)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final supportSection = _support(l10n);
    final notificationsSection = _notifications(l10n);
    final version = versionLabel;
    return AppContentWidth(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (stale) ...[
            AppStaleBanner(message: l10n.riderStaleNotice),
            const SizedBox(height: AppSpacing.md),
          ],
          RiderProfileIdentity(profile: profile),
          const SizedBox(height: AppSpacing.lg),
          _languages(l10n),
          if (notificationsSection != null) ...[
            const SizedBox(height: AppSpacing.lg),
            notificationsSection,
          ],
          if (supportSection != null) ...[
            const SizedBox(height: AppSpacing.lg),
            supportSection,
          ],
          const SizedBox(height: AppSpacing.lg),
          RiderProfileFooter(
            onLogOut: onLogOut,
            onDelete: onDelete,
            deletionRequested: profile.deletionRequested,
          ),
          if (version != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: Center(
                child: Text(
                  l10n.riderVersion(version),
                  style: text.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
