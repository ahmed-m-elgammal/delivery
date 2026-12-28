import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// One address the customer can pick: the radio, their own label, the line and
/// the phone.
///
/// Drawn by the address picker sheet and by the checkout's address step, which
/// is why it is a widget of its own: the same row must read the same in both,
/// and a second copy of it would drift.
class AddressChoiceCard extends StatelessWidget {
  const AddressChoiceCard({
    required this.address,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final CustomerAddress address;

  /// Whether this is the address the order goes to now.
  final bool selected;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final label = address.label;
    return AppCard(
      onTap: onTap,
      color: selected ? AppColors.primarySoft : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_unchecked_rounded,
            color: selected ? AppColors.primary : AppColors.textSecondary,
            size: AppIconSize.step,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (label != null && label.isNotEmpty)
                      Flexible(
                        child: Text(
                          label,
                          style: textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (address.isDefault) ...[
                      const SizedBox(width: AppSpacing.xs),
                      AppStatusPill(
                        label: l10n.addressIsDefault,
                        tone: AppStatusTone.success,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                AppBidiText(address.line, style: textTheme.bodyMedium),
                if (address.phone.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    address.phone,
                    textDirection: TextDirection.ltr,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
