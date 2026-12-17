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
/// The window height at which the login screen stops treating itself as short.
///
/// The badge is flexible below it and fixed above it, so this is the one height
/// where a fixed badge has to fit next to the spacers: it needs slack, not just
/// a few pixels more than the small-phone case.
///
/// Measured, not estimated: at 780 with a 1.3 text scale and the misconfigured
/// sentence on screen the roomy layout overflowed by 37 px, so the content is
/// about 817 and 780 was never enough. 840 leaves room above that and still
/// keeps an ordinary phone (844 tall) on the roomy side.
const double _roomyHeight = 840;

/// The box the short layout's badge floor is applied to.
///
/// Named so a test can measure the floor instead of trusting that the widget is
/// still there: delete the ConstrainedBox and the finder fails.
const Key loginBadgeFloorKey = ValueKey('login-badge-floor');

/// The smallest the badge is allowed to get before it stops shrinking.
///
/// The badge block is 92 * 1.4 tall plus the app name under it, so this is a
/// little over half its natural height: readable, and still the first thing to
/// give way when the column runs out of room.
const double _badgeMinHeight = 96;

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
    // A short window - a small phone, a split screen, a landscape hold - gives
    // up the decorative breathing room before it gives up anything the person
    // has to tap. The badge and the taglines are decoration; the two buttons and
    // the guest link are the screen's job. A tall window is unchanged.
    //
    // 840 rather than 700: the switch is where the badge stops being flexible
    // and the spacers come back, so it has to sit at a height with slack left
    // over. At 700 with a 1.3 text scale the longest failure sentence had
    // nothing left to give and that band overflowed where 699 was fine, and at
    // 780 the same test showed the roomy layout still 37 px short.
    final roomy = MediaQuery.sizeOf(context).height >= _roomyHeight;
    final gap = roomy ? AppSpacing.md : AppSpacing.sm;
    final footGap = roomy ? AppSpacing.lg : AppSpacing.sm;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const LoginBackground(),
          SafeArea(
            // buttons and text cap at the content width on tablets
            // (Ali 52780749); the background stays full-bleed.
            child: AppContentWidth(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  children: [
                    if (roomy) const Spacer(flex: 2),
                    // On a short window the badge is the one thing that gives
                    // way: it is decoration, and as the column's only flexible
                    // child it absorbs whatever the buttons and the failure line
                    // need, so the actions can never be pushed off the bottom.
                    if (roomy)
                      _BadgeWithSparkles(appName: l10n.appName)
                    else
                      Flexible(
                        // Floored: with no minimum the badge shrank to a sliver
                        // on a small phone with large accessibility text - about
                        // a quarter of its size at a 1.5 scale - so the app's own
                        // name became unreadable. It still gives way first, it
                        // just stops at a size a person can read.
                        child: ConstrainedBox(
                          key: loginBadgeFloorKey,
                          constraints: const BoxConstraints(
                            minHeight: _badgeMinHeight,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _BadgeWithSparkles(appName: l10n.appName),
                          ),
                        ),
                      ),
                    SizedBox(height: gap),
                    Text(
                      l10n.taglineArabic,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.onPrimary,
                      ),
                    ),
                    Text(
                      l10n.taglineLatin,
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.onPrimary.withValues(alpha: 0.85),
                      ),
                    ),
                    if (roomy) const Spacer(flex: 3),
                    ListenableBuilder(
                      listenable: _vm,
                      builder: (context, _) => Column(
                        children: [
                          if (_vm.failed)
                            // The failure line gets its own bounded space and
                            // wraps inside it. The misconfigured sentence is
                            // the one that has to be read in full - it is the
                            // only failure the person holding the phone can act
                            // on - so it is never clipped, and it never grows
                            // far enough to push the buttons off the screen.
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: roomy ? 132 : 96,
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
                            onPressed: _vm.loading ? null : _vm.signInWithApple,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          SizedBox(
                            width: double.infinity,
                            child: AppButton(
                              label: l10n.continueWithGoogle,
                              kind: AppButtonKind.provider,
                              leading: const GoogleGLogo(),
                              loading: _vm.pending == LoginOutcome.google,
                              onPressed: _vm.loading
                                  ? null
                                  : _vm.signInWithGoogle,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: gap),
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
                          color: AppColors.onPrimary.withValues(alpha: 0.85),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        // Flexible, not free: at 320 wide with a 1.3 text scale
                        // this row ran 62 px off the right edge, and the line is
                        // a reassurance nobody can act on if half of it is gone.
                        Flexible(
                          child: Text(
                            l10n.fastSecureLogin,
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.onPrimary.withValues(alpha: 0.85),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: footGap),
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
