import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_refusal.dart';

/// The reason list behind "customer refused".
///
/// One row per reason a rider may record, in the order the server's list puts
/// them. Nothing is sent from here: the caller confirms first, because a
/// refusal ends the order for this bag and cannot be taken back.
Future<String?> showRiderRefusalSheet(BuildContext context) {
  final l10n = RiderLocalizations.of(context);
  final text = Theme.of(context).textTheme;
  final scheme = Theme.of(context).colorScheme;
  return AppBottomSheet.show<String>(
    context,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.riderRefuseTitle, style: text.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.riderRefuseBody,
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.md),
        for (final code in riderRefusalReasons)
          AppSheetOption(
            icon: Icons.radio_button_unchecked_rounded,
            label: riderRefusalReasonLabel(l10n, code),
            onTap: () => Navigator.of(context).pop(code),
          ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: l10n.riderCancel,
          kind: AppButtonKind.text,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}

/// The words for one reason code. A code this build has no string for falls
/// back to the code itself rather than an empty row, the way every other
/// server-supplied code is drawn in this app.
String riderRefusalReasonLabel(RiderLocalizations l10n, String code) =>
    switch (code) {
      'wrong_item' => l10n.riderRefuseWrongItem,
      'missing_item' => l10n.riderRefuseMissingItem,
      'damaged' => l10n.riderRefuseDamaged,
      'cold_or_not_as_described' => l10n.riderRefuseColdOrNotAsDescribed,
      'late_past_promise' => l10n.riderRefuseLatePastPromise,
      'changed_mind' => l10n.riderRefuseChangedMind,
      'no_answer_at_the_door' => l10n.riderRefuseNoAnswer,
      'wrong_address' => l10n.riderRefuseWrongAddress,
      'rider_never_arrived' => l10n.riderRefuseRiderNeverArrived,
      _ => code,
    };
