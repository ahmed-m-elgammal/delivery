import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import 'rider_notice.dart';

/// The rider's two confirmations (go offline, log out): a title, one line and
/// two stacked 56 px buttons. [primaryLabel] is the filled one and the safe
/// choice. Returns true for the filled button and false for the outlined one.
/// A tap outside, back or a swipe returns null, which callers treat as the
/// safe choice (nothing changes).
Future<bool?> showRiderStackedDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String primaryLabel,
  required String secondaryLabel,
}) => AppDialog.show<bool>(
  context,
  title: title,
  body: body,
  actions: [
    SizedBox(
      width: double.maxFinite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: AppSize.primaryAction,
            child: AppButton(
              label: primaryLabel,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: AppSize.primaryAction,
            child: AppButton(
              label: secondaryLabel,
              kind: AppButtonKind.secondary,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ),
        ],
      ),
    ),
  ],
);

/// A refusal on its own: the warning line and one "OK" button.
Future<void> showRiderNoticeDialog(
  BuildContext context,
  String message, {
  String? extra,
}) {
  final l10n = RiderLocalizations.of(context);
  return showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RiderNotice(message: message),
          if (extra != null) ...[
            const SizedBox(height: AppSpacing.sm),
            RiderNotice(message: extra),
          ],
        ],
      ),
      actions: [
        SizedBox(
          width: double.maxFinite,
          height: AppSize.primaryAction,
          child: AppButton(
            label: l10n.riderOk,
            onPressed: () => Navigator.of(dialog).pop(),
          ),
        ),
      ],
    ),
  );
}
