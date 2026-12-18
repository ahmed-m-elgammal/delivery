import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/settings_localizations.dart';

/// The bottom of the profile screen: the two legal documents as small text
/// links, with the app version under them (Ali 123035249).
///
/// It replaces the Legal card. Each link is a 48 px tap target even though it
/// reads as small text, and the links are quiet: the crimson on this screen is
/// the order-updates toggle and the primary actions.
class SettingsFooter extends StatelessWidget {
  const SettingsFooter({
    this.onOpenTerms,
    this.onOpenPrivacy,
    this.version,
    super.key,
  });

  /// Opens the bundled Terms of Service. Null draws no link.
  final VoidCallback? onOpenTerms;

  /// Opens the bundled Privacy Policy. Null draws no link.
  final VoidCallback? onOpenPrivacy;

  /// The app's version, already formatted (for example "0.0.1"). Null draws
  /// no version line, which is what a preview or a test without a build
  /// number gets.
  final String? version;

  @override
  Widget build(BuildContext context) {
    final onOpenTerms = this.onOpenTerms;
    final onOpenPrivacy = this.onOpenPrivacy;
    final version = this.version;
    // before the lookup, as the legal section it replaces did: an instance
    // with nothing to show needs no settings localizations, and a preview or
    // a test that passes none must not crash (App Store review 1)
    if (onOpenTerms == null && onOpenPrivacy == null && version == null) {
      return const SizedBox.shrink();
    }
    final l10n = SettingsLocalizations.of(context);
    final links = <Widget>[
      if (onOpenTerms != null) _FooterLink(l10n.termsLabel, onOpenTerms),
      if (onOpenPrivacy != null) _FooterLink(l10n.privacyLabel, onOpenPrivacy),
    ];
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        if (links.isNotEmpty)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < links.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.lg),
                links[i],
              ],
            ],
          ),
        if (version != null)
          Text(
            l10n.versionLabel(version),
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
      ],
    );
  }
}

/// One small text link in the footer, still a full tap target.
class _FooterLink extends StatelessWidget {
  const _FooterLink(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: AppColors.textSecondary,
      decoration: TextDecoration.underline,
    );
    return InkWell(
      onTap: onTap,
      // Terms and Privacy are controls, not sentences: a reader that only
      // hears the words never learns they can be opened. They are links
      // rather than buttons because they open a document
      child: Semantics(
        link: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
          child: Center(widthFactor: 1, child: Text(label, style: style)),
        ),
      ),
    );
  }
}
