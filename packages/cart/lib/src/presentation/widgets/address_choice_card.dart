import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// One address the customer can pick: the radio, their own label, the line, the
/// parts of the door and the phone.
///
/// Drawn by the address picker sheet and by the checkout's address step, which
/// is why it is a widget of its own: the same row must read the same in both,
/// and a second copy of it would drift.
///
/// The four parts of the door (0156) are read back with the address and drawn
/// here, because a floor or a flat the customer cannot see again is a floor or a
/// flat they cannot correct. Each one draws only when it has something in it:
/// an address saved before 0156, or saved with the box left blank, must not
/// leave an empty line where a floor would be.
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
    final door = [
      if (address.floor != null)
        (l10n.addressFloorLabel, address.floor!),
      if (address.apartment != null)
        (l10n.addressApartmentLabel, address.apartment!),
    ];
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
                // the floor and the flat on one line: they belong together and
                // neither means anything to the rider without the other
                if (door.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final part in door)
                          _LabelledPart(
                            label: part.$1,
                            value: part.$2,
                            style: textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                if (address.landmark != null)
                  _IconLine(
                    icon: Icons.place_outlined,
                    value: address.landmark!,
                    style: textTheme.bodySmall,
                  ),
                if (address.note != null)
                  _IconLine(
                    icon: Icons.sticky_note_2_outlined,
                    value: address.note!,
                    style: textTheme.bodySmall,
                  ),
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

/// A label and its value side by side, in the reading direction of the screen:
/// the label is the app's word ("Floor"), the value is what the customer typed.
class _LabelledPart extends StatelessWidget {
  const _LabelledPart({
    required this.label,
    required this.value,
    required this.style,
  });

  final String label;
  final String value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: style?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(width: AppSpacing.xs),
        AppBidiText(value, style: style),
      ],
    );
  }
}

/// A part of the door that needs no label of ours: the landmark and the note are
/// the customer's own words, and the icon says which one it is without a second
/// sentence in every language.
class _IconLine extends StatelessWidget {
  const _IconLine({
    required this.icon,
    required this.value,
    required this.style,
  });

  final IconData icon;
  final String value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppIconSize.meta, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: AppBidiText(value, style: style)),
        ],
      ),
    );
  }
}
