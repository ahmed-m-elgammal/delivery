import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/rider_account.dart';

/// Avatar, name and phone. The avatar is neutral (never the error pink):
/// initials when there is a name, a person icon when there is not. With no
/// name the phone is the main line; with neither, nothing sits under the
/// avatar. The phone reads left to right whatever the screen's direction.
class RiderProfileHeader extends StatelessWidget {
  const RiderProfileHeader({required this.profile, super.key});

  final RiderProfile profile;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final name = profile.cleanName;
    final phone = profile.cleanPhone;
    return Column(
      children: [
        Container(
          width: AppSize.profileAvatar,
          height: AppSize.profileAvatar,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.quietSurface,
            shape: BoxShape.circle,
          ),
          child: name == null
              ? const Icon(
                  Icons.person_rounded,
                  size: AppIconSize.stateScreen,
                  color: AppColors.textSecondary,
                )
              : Text(
                  _initials(name),
                  style: textTheme.headlineSmall?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
        ),
        if (name != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            name,
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: AppFontWeights.emphasis,
            ),
          ),
        ],
        if (phone != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            phone,
            textDirection: TextDirection.ltr,
            style: name == null
                ? textTheme.headlineSmall?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  )
                : textTheme.bodyLarge,
          ),
        ],
      ],
    );
  }

  /// The first letters of the first two words.
  static String _initials(String name) {
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => String.fromCharCode(p.runes.first)).join();
  }
}
