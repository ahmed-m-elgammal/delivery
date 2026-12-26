import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Delivery address card at the top of the cart (wireframe 3-checkout:
/// "Deliver to" + address + ETA, Change on the trailing side).
///
/// Change opens the address picker, so the customer picks the address this
/// order goes to here instead of going into the profile first. With no picker
/// to open (a build with no backend) it reads as plain text, not as a control
/// that looks tappable and does nothing.
class DeliverToCard extends StatelessWidget {
  const DeliverToCard({
    required this.addressLine,
    required this.etaLine,
    this.scheduledFor,
    this.addressLabel,
    this.onChange,
    super.key,
  });

  /// The address this order goes to, already localized or the customer's own
  /// words.
  final String addressLine;

  /// The service area under the address, already localized (the city and the
  /// governorate the backend names); null when it names neither, and the card
  /// then draws no line rather than a place nobody set.
  final String? etaLine;

  /// The time the customer scheduled this order for; null when it is for now.
  ///
  /// When it is set the card says the chosen time instead of the ASAP estimate:
  /// an order for 7pm that still reads "35-45 min" under the address is the
  /// card arguing with the time row right above it.
  final DateTime? scheduledFor;

  /// The customer's name for the place (Home, Work); null when they left it
  /// blank or there is nothing to name.
  final String? addressLabel;

  /// Opens the address picker; null when the customer cannot change the
  /// address here.
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final l10n = CartLocalizations.of(context);
    final label = addressLabel;
    final onChange = this.onChange;
    final scheduled = scheduledFor;
    final secondLine = scheduled == null
        ? etaLine
        : l10n.deliverToScheduledAt(
            AppDateFormat.time(
              scheduled.toLocal(),
              Localizations.localeOf(context).languageCode,
            ),
          );
    final caption = theme.labelSmall?.copyWith(
      color: AppColors.textSecondary,
      letterSpacing: 0.5,
    );
    return AppCard(
      child: Row(
        children: [
          const Icon(
            Icons.location_on_rounded,
            color: AppColors.primary,
            size: AppIconSize.headerAction,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(l10n.deliverTo.toUpperCase(), style: caption),
                    if (label != null && label.isNotEmpty) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          label,
                          style: caption?.copyWith(color: AppColors.primary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                AppBidiText(addressLine, style: theme.titleMedium),
                if (secondLine != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    secondLine,
                    style: theme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onChange == null)
            Text(
              l10n.changeAddress,
              style: theme.titleSmall?.copyWith(
                color: AppColors.textSecondary,
                decoration: TextDecoration.underline,
              ),
            )
          else
            TextButton(
              onPressed: onChange,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                minimumSize: const Size(AppSize.tapTarget, AppSize.tapTarget),
              ),
              child: Text(
                l10n.changeAddress,
                style: theme.titleSmall?.copyWith(
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
