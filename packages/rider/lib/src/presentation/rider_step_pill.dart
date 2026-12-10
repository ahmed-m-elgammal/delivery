import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';

/// The pill a rider sees for a step code, shared by the bag card and the job
/// card so the same code never reads two ways on one screen.
///
/// The code is data (`status_steps.code`, rule 6): an unknown code falls back
/// to a neutral "in progress" pill rather than inventing a step.
(String, AppStatusTone) riderStepPill(
  RiderLocalizations l10n,
  String code,
) => switch (code) {
  'accepted' => (l10n.riderStatusAccepted, AppStatusTone.warning),
  'ready' => (l10n.riderStatusReady, AppStatusTone.warning),
  'picked_up' => (l10n.riderStatusPickedUp, AppStatusTone.inProgress),
  'on_the_way' => (l10n.riderStatusOnTheWay, AppStatusTone.inProgress),
  _ => (l10n.riderStatusOther, AppStatusTone.neutral),
};
