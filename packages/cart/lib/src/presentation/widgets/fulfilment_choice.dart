import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Delivery or pickup at the top of checkout (rules-v1 section 9, 0045).
/// Two chips, because both choices are words the customer already uses; a
/// switch would hide one of them behind "off".
class FulfilmentChoice extends StatelessWidget {
  const FulfilmentChoice({
    required this.value,
    required this.onChanged,
    this.pickupAvailable = true,
    this.pickupBlockedLine,
    super.key,
  });

  final Fulfilment value;
  final ValueChanged<Fulfilment> onChanged;

  /// False when the cart cannot be collected (more than one vendor, or a
  /// vendor with no branch): the pickup chip is shown disabled with the reason
  /// under it, instead of letting the backend refuse at place time.
  final bool pickupAvailable;

  /// Why pickup cannot be chosen right now; null hides the line.
  final String? pickupBlockedLine;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final blocked = pickupBlockedLine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            AppChip(
              label: l10n.fulfilmentDelivery,
              selected: value == Fulfilment.delivery,
              onSelected: (_) => onChanged(Fulfilment.delivery),
            ),
            AppChip(
              label: l10n.fulfilmentPickup,
              selected: value == Fulfilment.pickup,
              onSelected: pickupAvailable
                  ? (_) => onChanged(Fulfilment.pickup)
                  : null,
            ),
          ],
        ),
        if (blocked != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            blocked,
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ],
    );
  }
}
