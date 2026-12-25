import 'package:core/core.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/auth_localizations.dart';
import 'login_view_model.dart';
import 'widgets/apple_sign_in_button.dart';
import 'widgets/google_g_logo.dart';
import 'widgets/login_background.dart';
import 'widgets/login_badge.dart';
import 'widgets/login_error_line.dart';
import 'widgets/terms_footer.dart';

/// Login/signup screen: crimson re-do of Ali's reference (Telegram
/// 52207415) - brand badge, taglines, Apple and Google pills, guest link and the
/// legal footer over the floating-icon gradient. Built from shared_ui
/// components; state lives in [LoginViewModel].
///
/// One layout at every window height: the badge block and the taglines in the
/// upper part, the two ways in and the guest link in the lower part, the legal
/// footer the last thing at the bottom. [build] explains how that holds at every
/// height without a height switch.

/// The badge block's box, named so a test can measure it instead of trusting
/// that the badge is still drawn at the size the design calls for.
const Key loginBadgeBlockKey = ValueKey('login-badge-block');

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onContinue,
    this.viewModel,
    this.onOpenTerms,
    this.onOpenPrivacy,
  });

  /// Where to go once the user has continued (google, apple or guest).
  final void Function(BuildContext context, LoginOutcome outcome) onContinue;

  /// Test hook; null creates the default view model.
  final LoginViewModel? viewModel;

  /// Open the Terms of Service / Privacy Policy screens. The composition
  /// root owns them; null leaves the footer links inert.
  final void Function(BuildContext context)? onOpenTerms;
  final void Function(BuildContext context)? onOpenPrivacy;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final LoginViewModel _vm = widget.viewModel ?? LoginViewModel();

  @override
  void initState() {
    super.initState();
    _vm.addListener(_onChanged);
  }

  void _onChanged() {
    final outcome = _vm.outcome;
    if (outcome != null && mounted) widget.onContinue(context, outcome);
  }

  @override
  void dispose() {
    _vm
      ..removeListener(_onChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AuthLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    // One layout at every height, filling the window instead of switching
    // between two at a height. The switch that used to be here - 840, raised
    // there so the roomy layout would not overflow at a 1.3 text scale with the
    // longest failure sentence on screen - put every ordinary phone on the
    // cramped side, and the cramped side had no flexible gap under the
    // taglines: the whole column packed against the top and left the bottom
    // third of the screen empty, with the legal footer riding up onto the
    // background icons.
    //
    // The two Spacers always take the slack, in the proportions the design was
    // drawn at (2 parts above the badge block, 3 between the taglines and the
    // buttons). When the window genuinely cannot hold the content - a 320x568
    // phone at a large text scale showing the longest failure sentence - the
    // column grows to its own height and the screen scrolls instead of
    // overflowing, so nothing the person has to tap is ever pushed off.
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const LoginBackground(),
          SafeArea(
            // buttons and text cap at the content width on tablets
            // (Ali 52780749); the background stays full-bleed.
            child: AppContentWidth(
              child: LayoutBuilder(
                builder: (context, viewport) => SingleChildScrollView(
                  child: ConstrainedBox(
                    // at least the window tall, so the Spacers below always have
                    // slack to give and the footer lands on the bottom edge
                    constraints: BoxConstraints(minHeight: viewport.maxHeight),
                    child: IntrinsicHeight(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          children: [
                            const Spacer(flex: 2),
                            KeyedSubtree(
                              key: loginBadgeBlockKey,
                              child: _BadgeWithSparkles(appName: l10n.appName),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              l10n.taglineArabic,
                              style: textTheme.titleMedium?.copyWith(
                                color: AppColors.onPrimary,
                              ),
                            ),
                            Text(
                              l10n.taglineLatin,
                              style: textTheme.titleSmall?.copyWith(
                                color: AppColors.onPrimary.withValues(
                                  alpha: 0.85,
                                ),
                              ),
                            ),
                            const Spacer(flex: 3),
                            ListenableBuilder(
                              listenable: _vm,
                              builder: (context, _) => Column(
                                children: [
                                  if (_vm.failed)
                                    // The failure line gets its own bounded
                                    // space and wraps inside it. The
                                    // misconfigured sentence is the one that has
                                    // to be read in full - it is the only
                                    // failure the person holding the phone can
                                    // act on - so it is never clipped, and it
                                    // never grows far enough to push the buttons
                                    // off the screen.
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxHeight: AppSize.loginFailureLine,
                                      ),
                                      child: SingleChildScrollView(
                                        child: LoginErrorLine(
                                          message: _vm.providerDisabled
                                              ? l10n.signInAppleNotEnabled
                                              : _vm.misconfigured
                                              ? l10n.signInNotConfigured
                                              : _vm.networkFailure
                                              ? l10n.signInNetwork
                                              : l10n.signInFailed,
                                        ),
                                      ),
                                    ),
                                  AppleSignInButton(
                                    loading: _vm.pending == LoginOutcome.apple,
                                    onPressed: _vm.loading
                                        ? null
                                        : _vm.signInWithApple,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  SizedBox(
                                    width: double.infinity,
                                    child: AppButton(
                                      label: l10n.continueWithGoogle,
                                      kind: AppButtonKind.provider,
                                      leading: const GoogleGLogo(),
                                      loading:
                                          _vm.pending == LoginOutcome.google,
                                      onPressed: _vm.loading
                                          ? null
                                          : _vm.signInWithGoogle,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _OrDivider(label: l10n.orContinueWith),
                            TextButton(
                              onPressed: _vm.exploreAsGuest,
                              child: Text(
                                l10n.exploreAsGuest,
                                style: textTheme.titleSmall?.copyWith(
                                  color: AppColors.onPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.verified_user_rounded,
                                  size: AppSize.authProviderIcon,
                                  color: AppColors.onPrimary.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                // Flexible, not free: at 320 wide with a 1.3
                                // text scale this row ran 62 px off the right
                                // edge, and the line is a reassurance nobody can
                                // act on if half of it is gone.
                                Flexible(
                                  child: Text(
                                    l10n.fastSecureLogin,
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.onPrimary.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            TermsFooter(
                              onOpenTerms: widget.onOpenTerms == null
                                  ? null
                                  : () => widget.onOpenTerms!(context),
                              onOpenPrivacy: widget.onOpenPrivacy == null
                                  ? null
                                  : () => widget.onOpenPrivacy!(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The badge with the app name and two twinkling Lottie sparkles.
class _BadgeWithSparkles extends StatelessWidget {
  const _BadgeWithSparkles({required this.appName});

  final String appName;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: AppSize.loginBadge * 2,
          height: AppSize.loginBadge * 1.4,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const LoginBadge(),
              PositionedDirectional(
                top: 0,
                end: AppSpacing.xs,
                child: Lottie.asset(
                  'assets/lottie/sparkle.json',
                  package: 'auth',
                  width: AppSize.sparkle,
                  height: AppSize.sparkle,
                  repeat: true,
                ),
              ),
              PositionedDirectional(
                bottom: 0,
                start: AppSpacing.xs,
                child: Lottie.asset(
                  'assets/lottie/sparkle.json',
                  package: 'auth',
                  width: AppSize.sparkle,
                  height: AppSize.sparkle,
                  repeat: true,
                ),
              ),
            ],
          ),
        ),
        Text(
          appName,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            color: AppColors.onPrimary,
            fontWeight: AppFontWeights.emphasis,
          ),
        ),
      ],
    );
  }
}

/// The "or continue with" divider with a line each side.
class _OrDivider extends StatelessWidget {
  const _OrDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: Divider(color: AppColors.onPrimary.withValues(alpha: 0.4)),
    );
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.onPrimary.withValues(alpha: 0.85)),
          ),
        ),
        line,
      ],
    );
  }
}
