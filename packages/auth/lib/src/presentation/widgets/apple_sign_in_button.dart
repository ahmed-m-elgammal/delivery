import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../../l10n/auth_localizations.dart';
import 'apple_logo.dart';

/// Sign in with Apple, drawn Apple's way.
///
/// The button is Apple's own control (the sign_in_with_apple package draws the
/// shape, the glyph and the label to Apple's button guidelines, in the same
/// white as the Google pill), and the sheet it opens is Apple's system sheet,
/// so the app never shows a provider page of its own. Nothing here restyles
/// it: only the height and the corner radius match the pill beside it, which
/// Apple's guidelines allow.
///
/// While an attempt runs the row keeps the white pill and the spinner the
/// Google row uses, so only the tapped provider moves and the layout does not
/// jump.
class AppleSignInButton extends StatelessWidget {
  const AppleSignInButton({
    super.key,
    required this.onPressed,
    this.loading = false,
  });

  /// Null disables the button (a sign-in is already running).
  final VoidCallback? onPressed;

  /// True while this is the provider in flight.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final l10n = AuthLocalizations.of(context);
    if (loading) {
      // full width, like the idle state and like the Google row: the parent
      // column is centred, so an unwrapped pill would shrink to its content
      return SizedBox(
        width: double.infinity,
        child: AppButton(
          label: l10n.continueWithApple,
          kind: AppButtonKind.provider,
          leading: const AppleLogo(),
          loading: true,
          onPressed: onPressed,
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      child: SignInWithAppleButton(
        text: l10n.continueWithApple,
        height: AppSize.tapTarget,
        // the same stadium shape as the Google pill beside it
        borderRadius: BorderRadius.circular(AppSize.tapTarget / 2),
        style: SignInWithAppleButtonStyle.white,
        onPressed: onPressed,
      ),
    );
  }
}
