import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';

/// The sheet shown on the rider's tap on Go online, before the system asks.
///
/// Same shape as the push sheet (push_prompt_host.dart) for the same reason: it
/// names what the app does with the permission, offers no reward, plays on
/// nothing, and has one button. It says "while the app is open" because that is
/// what the writer does (0176): the position stops the moment the app is not in
/// front of the rider.
class RiderLocationSheet extends StatelessWidget {
  const RiderLocationSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.riderLocationSheetTitle, style: text.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Text(l10n.riderLocationSheetBody, style: text.bodyMedium),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: l10n.riderLocationSheetContinue,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}
