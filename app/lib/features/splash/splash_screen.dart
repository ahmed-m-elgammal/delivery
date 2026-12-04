import 'package:core/core.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'splash_view_model.dart';
import 'widgets/splash_burst_background.dart';

/// Opening screen: the white Speed M mark over the crimson burst, a
/// Lottie speed-line accent and the app name, then hands off to
/// [destination] once the view model's hold time elapses.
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
        MaterialPageRoute<void>(builder: (_) => widget.destination),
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const SplashBurstBackground(),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: AppSize.splashArt,
                  height: AppSize.splashArt,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Lottie.asset(
                        'assets/lottie/splash_speed.json',
                        width: AppSize.splashArt,
                        height: AppSize.splashArt,
                        repeat: true,
                      ),
                      Transform.translate(
                        // The trimmed asset re-centers the glyph; keep
                        // the offset the original canvas artwork had.
                        offset: Offset(
                          AppSize.splashMark * AppSize.brandMarkCenterDx,
                          AppSize.splashMark * AppSize.brandMarkCenterDy,
                        ),
                        child: Image.asset(
                          'assets/brand/marketak_mark.png',
                          package: 'shared_ui',
                          width: AppSize.splashMark * AppSize.brandMarkScale,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  l10n.appName,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: AppColors.onPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                // OTA rehearsal only: a marker a person holding the phone can
                // see, so the patch applying is visible rather than inferred.
                // This branch never lands on main.
                Text(
                  'OTA rehearsal patch',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.onPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
