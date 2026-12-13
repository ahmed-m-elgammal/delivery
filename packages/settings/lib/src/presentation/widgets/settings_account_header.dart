import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/settings_localizations.dart';

/// Who this profile belongs to, on its own tonal card at the top of the
/// screen (Ali 123035249). It sits outside the Account group so the first row
/// of that group can be Order history, as he asked.
///
/// A guest gets the same card with the sign-in action in it, which is where
/// the guest screen already put that action.
class SettingsAccountHeader extends StatelessWidget {
  const SettingsAccountHeader({
    required this.name,
    this.contact,
    this.onSignIn,
    super.key,
  });

  /// The customer's name, or the localized guest label.
  final String name;

  /// The customer's phone; null for a guest.
  final String? contact;

  /// Opens sign-in. Null draws no action.
  final VoidCallback? onSignIn;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final contact = this.contact;
    final onSignIn = this.onSignIn;
    return AppCard(
      color: AppColors.surface,
      elevation: AppElevation.flat,
      child: Row(
        children: [
          Container(
            width: AppSize.profileAvatarSmall,
            height: AppSize.profileAvatarSmall,
            decoration: const BoxDecoration(
              color: AppColors.neutralTint,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.person_rounded,
              size: AppIconSize.headerAction,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                if (contact != null)
                  Text(
                    contact,
                    textDirection: TextDirection.ltr,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          if (onSignIn != null) ...[
            const SizedBox(width: AppSpacing.sm),
            AppButton(
              label: SettingsLocalizations.of(context).signInLabel,
              kind: AppButtonKind.secondary,
              onPressed: onSignIn,
            ),
          ],
        ],
      ),
    );
  }
}
