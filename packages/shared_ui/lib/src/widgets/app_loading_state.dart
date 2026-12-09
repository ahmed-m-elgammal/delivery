import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_spinner.dart';
import 'state_screen_base.dart';

/// A wait, said out loud, in the same shape as the empty and error states: a
/// spinner where their accent sits, the same title, the same optional second
/// line.
///
/// It exists because a bare spinner on a blank screen is indistinguishable
/// from a screen that failed to paint: on the map picker the wait before the
/// map could be drawn was one small spinner on an empty cream field, and it
/// read as a rendering bug rather than as "this is coming". Words are what
/// separate a wait from a failure, so the wait gets words.
class AppLoadingState extends StatelessWidget {
  const AppLoadingState({required this.title, this.message, super.key});

  final String title;

  /// What is being waited for, or how long it usually takes. Optional.
  final String? message;

  @override
  Widget build(BuildContext context) {
    return StateScreenBase(
      title: title,
      message: message,
      leading: const SizedBox.square(
        dimension: AppSize.stateArt,
        child: Center(child: AppSpinner()),
      ),
    );
  }
}
