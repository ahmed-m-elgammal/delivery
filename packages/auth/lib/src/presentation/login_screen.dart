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
                    const Spacer(flex: 2),
                    _BadgeWithSparkles(appName: l10n.appName),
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
                        color: AppColors.onPrimary.withValues(alpha: 0.85),
                      ),
                    ),
                    const Spacer(flex: 3),
                    ListenableBuilder(
                      listenable: _vm,
                      builder: (context, _) => Column(
                        children: [
                          if (_vm.failed)
                            LoginErrorLine(
                              message: _vm.providerDisabled
                                  ? l10n.signInAppleNotEnabled
                                  : _vm.misconfigured
                                  ? l10n.signInNotConfigured
                                  : _vm.networkFailure
                                  ? l10n.signInNetwork
                                  : l10n.signInFailed,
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
                          color: AppColors.onPrimary.withValues(alpha: 0.85),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          l10n.fastSecureLogin,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.onPrimary.withValues(alpha: 0.85),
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
