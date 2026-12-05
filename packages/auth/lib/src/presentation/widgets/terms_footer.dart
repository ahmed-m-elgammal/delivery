import 'package:core/core.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/auth_localizations.dart';

/// Legal footer: agreement lead-in plus the Terms of Service and
/// Privacy Policy links (underlined and tappable when the composition
/// root passes the callbacks). All copy from the auth ARB.
class TermsFooter extends StatefulWidget {
  const TermsFooter({this.onOpenTerms, this.onOpenPrivacy, super.key});

  final VoidCallback? onOpenTerms;
  final VoidCallback? onOpenPrivacy;

  @override
  State<TermsFooter> createState() => _TermsFooterState();
}

class _TermsFooterState extends State<TermsFooter> {
  late final TapGestureRecognizer _terms = TapGestureRecognizer()
    ..onTap = () => widget.onOpenTerms?.call();
  late final TapGestureRecognizer _privacy = TapGestureRecognizer()
    ..onTap = () => widget.onOpenPrivacy?.call();

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AuthLocalizations.of(context);
    final base = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: AppColors.onPrimary.withValues(alpha: 0.85));
    const link = TextStyle(decoration: TextDecoration.underline);
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: l10n.termsPrefix),
          TextSpan(
            text: l10n.termsOfService,
            style: link,
            recognizer: widget.onOpenTerms == null ? null : _terms,
          ),
          TextSpan(text: l10n.termsAnd),
          TextSpan(
            text: l10n.privacyPolicy,
            style: link,
            recognizer: widget.onOpenPrivacy == null ? null : _privacy,
          ),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}
