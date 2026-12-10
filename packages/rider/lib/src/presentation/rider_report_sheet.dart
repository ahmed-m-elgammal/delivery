import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';

/// What the report sheet can hand back: the two moves that exist today.
enum RiderReportChoice { drop, help }

/// The report sheet behind the flag in the app bar.
///
/// Only the moves the app can actually make are drawn: handing the order back
/// before pickup (0155), and a chat with support. The reasons a rider might
/// report (the food is not ready, the customer is not answering, the address is
/// wrong) need a server-side path that does not exist yet, so they are not
/// offered as rows that would do nothing.
Future<RiderReportChoice?> showRiderReportSheet(
  BuildContext context, {
  required bool canDrop,
  required bool canHelp,
}) {
  final l10n = RiderLocalizations.of(context);
  final text = Theme.of(context).textTheme;
  final scheme = Theme.of(context).colorScheme;
  return AppBottomSheet.show<RiderReportChoice>(
    context,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.riderReportTitle, style: text.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.riderReportBody,
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.md),
        if (canDrop)
          AppSheetOption(
            icon: Icons.undo_rounded,
            label: l10n.riderDropAction,
            onTap: () => Navigator.of(context).pop(RiderReportChoice.drop),
          ),
        if (canHelp)
          AppSheetOption(
            icon: Icons.headset_mic_rounded,
            label: l10n.riderCallSupport,
            onTap: () => Navigator.of(context).pop(RiderReportChoice.help),
          ),
        if (!canDrop && !canHelp)
          Text(
            l10n.riderDropCallSupport,
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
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
