import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The login badge: white rounded square holding the crimson Speed M
/// mark (the mark asset is white-on-transparent, recolored with a
/// ColorFilter so it reads on the white badge).
class LoginBadge extends StatelessWidget {
  const LoginBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSize.loginBadge,
      height: AppSize.loginBadge,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Center(
        child: ColorFiltered(
          colorFilter: const ColorFilter.mode(
            AppColors.primary,
            BlendMode.srcIn,
          ),
          child: Image.asset(
            'assets/brand/marketak_mark.png',
            package: 'shared_ui',
            // trimmed glyph: keep the same visual width the padded
            // canvas gave inside the loginMark box
            width: AppSize.loginMark * 0.57,
          ),
        ),
      ),
    );
  }
}
