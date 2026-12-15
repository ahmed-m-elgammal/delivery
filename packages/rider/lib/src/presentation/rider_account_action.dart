import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';

/// The one control in the rider home's app bar: the account entry, or sign out
/// on a build with no account screens.
///
/// Its own file because the home sits at the 350-line cap (AGENTS.md rule 4)
/// and this is the piece of it that can leave without taking state with it.
class RiderAccountAction extends StatelessWidget {
  const RiderAccountAction({
    required this.services,
    required this.onSignOut,
    required this.onOpenAccount,
    super.key,
  });

  /// Null on a build without the account screens, which is a build with no
  /// profile to open: the bar then keeps its sign out button.
  final RiderAccountServices? services;

  final VoidCallback onSignOut;
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: services == null
          ? AppButton(
              label: l10n.riderSignOut,
              kind: AppButtonKind.text,
              onPressed: onSignOut,
            )
          : AppButton(
              label: l10n.riderAccountEntry,
              kind: AppButtonKind.text,
              leading: const Icon(Icons.person_rounded),
              onPressed: onOpenAccount,
            ),
    );
  }
}
