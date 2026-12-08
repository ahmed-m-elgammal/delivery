import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';

/// The rider's way back into the customer app. Secondary while there are
/// deliveries to work; primary when there is nothing else on the screen, so the
/// rider with no deliveries at all gets the loudest version of the one thing
/// they can do.
class RiderShopAsCustomerRow extends StatelessWidget {
  const RiderShopAsCustomerRow({
    required this.onTap,
    required this.primary,
    super.key,
  });

  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: AppButton(
        label: l10n.riderShopAsCustomer,
        kind: primary ? AppButtonKind.primary : AppButtonKind.secondary,
        onPressed: onTap,
      ),
    );
  }
}
