import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import 'rider_location_consent_view_model.dart';

/// The one line under the online pill that says what the app does with the
/// rider's position, at the moment of doubt rather than behind an icon.
///
/// It never threatens. The pool serves every online rider every order, so a
/// missing position costs the rider the sort, not the work: the sentence says
/// the list cannot put the nearest first, and nothing more. A rider who finds
/// out the bigger claim was false on a slow day is a rider who stops believing
/// the app.
class RiderLocationCaption extends StatelessWidget {
  const RiderLocationCaption({required this.consent, super.key});

  /// Null on a build with no location wiring: nothing draws.
  final RiderLocationConsentViewModel? consent;

  @override
  Widget build(BuildContext context) {
    final viewModel = consent;
    if (viewModel == null) return const SizedBox.shrink();
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        if (viewModel.state == RiderLocationConsent.unknown) {
          return const SizedBox.shrink();
        }
        if (viewModel.sharing) {
          return Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
            child: Text(l10n.riderLocationSharingOpen, style: text.bodySmall),
          );
        }
        return Padding(
          padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.riderLocationSharing, style: text.bodySmall),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.riderLocationDenied, style: text.bodySmall),
              AppButton(
                label: l10n.riderLocationOpenSettings,
                kind: AppButtonKind.text,
                onPressed: viewModel.busy ? null : viewModel.openSettings,
              ),
            ],
          ),
        );
      },
    );
  }
}
