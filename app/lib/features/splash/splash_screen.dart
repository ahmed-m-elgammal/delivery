import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'splash_view_model.dart';

/// Opening screen: the drawn Marketak rider on the cream ground, with the
/// bilingual headline over the clear band above him, then hands off to
/// [destination] once the view model's hold time elapses.
///
/// The art carries no words in its pixels: both languages read the same
/// picture, and the copy below is live text from the app's own
/// localisation (`splashHeadline*`, `splashSubtitle`), so Arabic renders as
/// Arabic rather than a mirrored English line.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.destination, this.viewModel});

  /// Where to go when the splash finishes.
  final Widget destination;

  /// Test hook; null creates the default view model.
  final SplashViewModel? viewModel;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  /// The rider art: 1080x2340, cream ground, no words in the pixels. The
  /// native launch screens (Android launch_background, iOS LaunchImage) draw
  /// the same picture, bottom-anchored, so the hand-off to this screen does
  /// not move the rider.
  static const String _art = 'assets/splash/splash_rider.png';

  /// Height over width of [_art].
  static const double _artAspect = 2340 / 1080;

  late final SplashViewModel _vm = widget.viewModel ?? SplashViewModel();

  @override
  void initState() {
    super.initState();
    _vm.addListener(_onChanged);
    _vm.start();
  }

  void _onChanged() {
    if (_vm.finished && mounted) {
      Navigator.of(context).pushReplacement(
        AppPageRoute<void>(
          builder: (_) => widget.destination,
          // the splash hands off with a fade, not a push
          transition: AppRouteTransition.fade,
        ),
      );
    }
  }

  @override
  void dispose() {
    _vm
      ..removeListener(_onChanged)
      ..dispose();
    super.dispose();
  }

  /// The rider, bottom-anchored so the cap sits where the native launch
  /// screens drew it.
  Widget _artWidget({required bool wide, required double artWidth}) {
    final art = Image.asset(
      _art,
      fit: wide ? BoxFit.contain : BoxFit.cover,
      alignment: Alignment.bottomCenter,
      excludeFromSemantics: true,
    );
    if (!wide) return art;
    // The art's ground and [AppColors.background] are the same cream to
    // within a few points, but the art carries a warm glow that reaches its
    // own edges. On a tablet the art stops short of the screen edges, so the
    // outer strip fades into the page instead of ending on a visible seam.
    //
    // The mask is given the art's own width, not the screen's: a ShaderMask
    // takes its bounds from the child it wraps, and in a Stack that fills the
    // screen the child was the whole screen, so the 3% fade landed on
    // background 25px in from the edge and the art's edge was never faded at
    // all. The tablet golden encoded that fault; it is regenerated with this.
    return Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        width: artWidth,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          // mask stops, not brand colours: the gradient says how much of the
          // art survives at each edge, so white is "all of it" and transparent
          // is "none of it" whatever the theme is
          shaderCallback: (bounds) => const LinearGradient(
            colors: [
              Colors.transparent,
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
            stops: [0, 0.03, 0.97, 1],
          ).createShader(bounds),
          child: art,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final headline = text.displaySmall?.merge(AppTypography.splashDisplay);
    final subtitle = text.bodyLarge?.merge(AppTypography.splashSubtitle);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          // A phone lays the art across the full width and takes the crop out
          // of the empty cream above the cap. On a tablet that same crop would
          // eat the band the copy sits in, so the art is scaled to the height
          // and the copy follows the art's width: the poster sits centred on
          // the cream ground, per AppLayout's wide-screen rule.
          final wide = constraints.maxWidth >= AppLayout.tabletBreakpoint;
          final artWidth = wide
              ? math.min(
                  constraints.maxHeight / _artAspect,
                  AppLayout.maxContentWidth,
                )
              : constraints.maxWidth;
          return Stack(
            fit: StackFit.expand,
            children: [
              _artWidget(wide: wide, artWidth: artWidth),
              Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: artWidth,
                  child: SafeArea(
                    bottom: false,
                    child: MediaQuery.withClampedTextScaling(
                      // Hero copy: it may grow a little with the reader's text
                      // size, never enough to reach the cap below it.
                      maxScaleFactor: 1.3,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          AppSpacing.xl,
                          AppSpacing.md,
                          AppSpacing.xl,
                          0,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: l10n.splashHeadlineLead),
                                  TextSpan(
                                    text: l10n.splashHeadlineAccent,
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                              textAlign: TextAlign.center,
                              style: headline,
                            ),
                            Text(
                              l10n.splashHeadlineTail,
                              textAlign: TextAlign.center,
                              style: headline,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              l10n.splashSubtitle,
                              textAlign: TextAlign.center,
                              style: subtitle?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
