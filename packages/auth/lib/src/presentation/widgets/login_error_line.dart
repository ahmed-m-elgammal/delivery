import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// One plain-language failure line shown above the sign-in buttons.
/// Announced to screen readers when it appears.
class LoginErrorLine extends StatelessWidget {
  const LoginErrorLine({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: AppSize.authProviderIcon,
              color: AppColors.onPrimary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppColors.onPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
