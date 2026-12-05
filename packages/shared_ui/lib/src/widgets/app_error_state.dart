import 'package:material_ui/material_ui.dart';

import 'state_screen_base.dart';

/// Full-screen error with retry.
class AppErrorState extends StatelessWidget {
  const AppErrorState({
    required this.message,
    this.retryLabel,
    this.onRetry,
    super.key,
  });

  final String message;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return StateScreenBase(
      title: message,
      icon: Icons.error_rounded,
      iconColor: Theme.of(context).colorScheme.error,
      actionLabel: retryLabel,
      onAction: onRetry,
    );
  }
}
