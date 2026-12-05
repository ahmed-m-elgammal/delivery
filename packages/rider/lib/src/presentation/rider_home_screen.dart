import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';

/// The rider's first screen. It holds the empty state and sign out; the list
/// of assigned deliveries replaces the body in the next change.
class RiderHomeScreen extends StatelessWidget {
  const RiderHomeScreen({required this.onSignOut, super.key});

  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return Scaffold(
      appBar: AppAppBar(
        title: l10n.riderHomeTitle,
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
            child: AppButton(
              label: l10n.riderSignOut,
              kind: AppButtonKind.text,
              onPressed: onSignOut,
            ),
          ),
        ],
      ),
      body: AppEmptyState(
        title: l10n.riderHomeEmptyTitle,
        message: l10n.riderHomeEmptyMessage,
      ),
    );
  }
}
