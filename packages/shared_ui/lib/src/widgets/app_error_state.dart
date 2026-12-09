import 'package:material_ui/material_ui.dart';

import 'app_state_art.dart';
import 'state_screen_base.dart';

/// Full-screen error with an optional retry. Pass [AppStateArt.offline]
/// when the load failed because the phone has no connection, so the
/// customer sees "you're offline" instead of a generic failure.
class AppErrorState extends StatelessWidget {
  const AppErrorState({
    required this.message,
    this.detail,
    this.art = AppStateArt.error,
    this.retryLabel,
    this.onRetry,
    super.key,
  });

  final String message;

  /// A second line under [message]: why it happened, or what the customer can
  /// still do. A title on its own says something went wrong and leaves the
  /// screen looking unfinished; the screens that pass this say what to do
  /// next. Optional, so the ones that already use this keep their one line.
  final String? detail;

  final AppStateArt art;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return StateScreenBase(
      title: message,
      art: art,
      message: detail,
      actionLabel: retryLabel,
      onAction: onRetry,
    );
  }
}
