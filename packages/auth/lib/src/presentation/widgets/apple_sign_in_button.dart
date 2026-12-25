import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/auth_localizations.dart';
import 'apple_logo.dart';

/// Sign in with Apple, in the same pill as the Google row.
///
/// The row used to hand the idle state to Apple's own SignInWithAppleButton,
/// which draws its label in the font bundled with that control. Beside our
/// Google pill, drawn in the app font, the two providers read as two different
/// apps on the first screen a new customer sees. Both states now use our
/// AppButton with the provider kind: same font, same height, same corner
/// radius, same white. The logo is still Apple's own AppleLogo, and the wording
/// still comes from l10n (continueWithApple).
///
/// The sheet it opens is still Apple's system sheet, so the app never shows a
/// provider page of its own, and the onPressed is the same callback as before:
/// nothing about the sign-in itself changes here.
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
    // full width, like the Google row: the parent column is centred, so an
    // unwrapped pill would shrink to its content
    return SizedBox(
      width: double.infinity,
      child: AppButton(
        label: l10n.continueWithApple,
        kind: AppButtonKind.provider,
        leading: const AppleLogo(),
        loading: loading,
        onPressed: onPressed,
      ),
    );
  }
}
