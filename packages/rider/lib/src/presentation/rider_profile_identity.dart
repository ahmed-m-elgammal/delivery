import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../domain/rider_account.dart';

/// Who the rider is, as the first thing on the account screen: the avatar, the
/// name and the phone on one line, so the page starts with the person rather
/// than with a stack of empty space.
///
/// The avatar is neutral (never the error pink): initials when there is a name,
/// a person icon when there is not. With no name the phone takes the main line;
/// with neither, the avatar stands alone. The phone reads left to right
/// whatever the screen's direction.
class RiderProfileIdentity extends StatelessWidget {
  const RiderProfileIdentity({required this.profile, super.key});

  final RiderProfile profile;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final name = profile.cleanName;
    final phone = profile.cleanPhone;
    final main = name == null
        ? text.titleLarge?.copyWith(fontWeight: AppFontWeights.emphasis)
        : text.bodyMedium?.copyWith(color: AppColors.textSecondary);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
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
                    style: text.headlineSmall?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: AppFontWeights.emphasis,
                    ),
                  ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (name != null)
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleLarge?.copyWith(
                      fontWeight: AppFontWeights.emphasis,
                    ),
                  ),
                if (phone != null)
                  Padding(
                    padding: EdgeInsets.only(
                      top: name == null ? 0 : AppSpacing.xs,
                    ),
                    // a phone number is read digit by digit, so it shrinks
                    // rather than clipping at the larger text scale
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        phone,
                        textDirection: TextDirection.ltr,
                        style: main,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The first letters of the first two words.
  static String _initials(String name) {
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => String.fromCharCode(p.runes.first)).join();
  }
}
