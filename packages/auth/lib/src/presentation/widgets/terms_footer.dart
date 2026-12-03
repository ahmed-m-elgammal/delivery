import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/auth_localizations.dart';

/// Legal footer: agreement lead-in plus the Terms of Service and
/// Privacy Policy links (underlined; destinations land with the legal
/// screens). All copy from the auth ARB.
class TermsFooter extends StatelessWidget {
  const TermsFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AuthLocalizations.of(context);
    final base = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppColors.onPrimary.withValues(alpha: 0.85),
        );
    const link = TextStyle(decoration: TextDecoration.underline);
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: l10n.termsPrefix),
          TextSpan(text: l10n.termsOfService, style: link),
          TextSpan(text: l10n.termsAnd),
          TextSpan(text: l10n.privacyPolicy, style: link),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}
