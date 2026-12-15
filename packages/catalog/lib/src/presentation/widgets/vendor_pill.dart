import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Small vendor pill (home vendor cards, vendor info card): filled
/// crimson with an icon for promos, a neutral chip for meta labels like
/// the delivery fee and who delivers (Ali 52402895/52413705). The meta
/// chip carried the brand tint until the neutral-surface pass.
class VendorPill extends StatelessWidget {
  const VendorPill({
    required this.label,
    this.icon,
    this.filled = false,
    super.key,
  });

  final String label;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final foreground = filled ? AppColors.onPrimary : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: filled ? AppColors.primary : AppColors.neutralTint,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: AppIconSize.meta, color: foreground),
            const SizedBox(width: AppSpacing.xs),
          ],
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: foreground),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
