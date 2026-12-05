import 'package:core/core.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

/// The small Lottie accent on a state screen (tasks 5.21): empty, error
/// or offline. Decoration only; the state's line of text carries the
/// meaning, so the art is hidden from screen readers.
enum AppStateArt {
  empty('assets/lottie/state_empty.json'),
  error('assets/lottie/state_error.json'),
  offline('assets/lottie/state_offline.json'),
  success('assets/lottie/state_success.json');

  const AppStateArt(this.asset);

  /// Package asset path, declared in this package's pubspec.
  final String asset;
}

/// Draws one [AppStateArt] at the state-screen size. It plays once and
/// rests: the accent should not keep asking for frames on a screen the
/// customer leaves open, and a looping Lottie would never let a widget
/// test settle. With animations off it holds the first frame, so
/// previews and golden tests stay stable.
class AppStateArtView extends StatelessWidget {
  const AppStateArtView({required this.art, super.key});

  final AppStateArt art;

  @override
  Widget build(BuildContext context) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: SizedBox(
        width: AppSize.stateArt,
        height: AppSize.stateArt,
        child: Lottie.asset(
          art.asset,
          package: 'shared_ui',
          fit: BoxFit.contain,
          animate: animate,
          repeat: false,
          errorBuilder: (context, error, stackTrace) => const Icon(
            Icons.info_outline,
            size: AppIconSize.stateScreen,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
