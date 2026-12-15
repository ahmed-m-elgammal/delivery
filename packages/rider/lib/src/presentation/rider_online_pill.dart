import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import 'rider_location_caption.dart';
import 'rider_location_scope.dart';
import 'rider_notice.dart';
import 'rider_presence_view_model.dart';
import 'rider_refusal_text.dart';
import 'rider_shift_caption.dart';
import 'rider_stacked_dialog.dart';

/// The presence control: the shift, and the online pill inside it.
///
/// Three states, and the words are the point (designer's read of the app, 15
/// Dec 2026):
///
///   no period     "Not on shift" and the one action, "Start shift". No Online
///                 and no Offline anywhere, because neither is true yet. This is
///                 also what a closed shift leaves behind: the payload carries
///                 the last period, so the bar reads `is_open` and never "there
///                 is a row".
///   on shift      the pill as it was, and under it the period: "On shift since
///                 9:12 AM" with a chevron into the shift's own screen.
///
/// A shift is the day and online is whether work is coming now, so the two are
/// drawn as two facts rather than one. The pill only ever shows state the
/// server accepted; a refusal or a failed write shows its sentence and one OK.
class RiderOnlineHeader extends StatelessWidget {
  const RiderOnlineHeader({
    required this.viewModel,
    required this.canCallSupport,
    this.onOpenShift,
    super.key,
  });

  final RiderPresenceViewModel viewModel;
  final bool canCallSupport;

  /// Opens the shift's screen. Null on a build without one: the caption line
  /// is then absent rather than a tap that goes nowhere.
  final VoidCallback? onOpenShift;

  Future<void> _tap(BuildContext context) async {
    final vm = viewModel;
    if (vm.busy || vm.online == null) return;
    if (vm.online == false) return vm.goOnline();
    if (!vm.needsConfirmToGoOffline) return vm.goOffline();
    final l10n = RiderLocalizations.of(context);
    final stay = await showRiderStackedDialog(
      context,
      title: l10n.riderOfflineTitle,
      body: l10n.riderOfflineBody,
      primaryLabel: l10n.riderStayOnline,
      secondaryLabel: l10n.riderTakeBreak,
    );
    // false is "Yes, take a break"; null (outside tap, back) changes nothing.
    // The break leaves the period open: the end is its own call (0188).
    if (stay == false) await vm.goOffline();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final shift = viewModel.shift;
        final l10n = RiderLocalizations.of(context);
        if (viewModel.noRiderRow) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: RiderNotice(
              message: canCallSupport
                  ? l10n.riderRefusedNoRiderRowSupport
                  : l10n.riderRefusedNoRiderRow,
            ),
          );
        }
        if (shift == null && viewModel.loadFailed) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: _UnknownPill(
              reading: viewModel.reading,
              onTap: viewModel.load,
            ),
          );
        }
        if (shift == null) return const SizedBox.shrink();
        final online = viewModel.online ?? false;
        final open = onOpenShift;
        final refusal = viewModel.refusal;
        final notice = refusal != null
            ? riderRefusalText(
                l10n,
                refusal,
                deletion: false,
                canCallSupport: canCallSupport,
              )
            : viewModel.writeFailed
            ? l10n.riderWriteFailed
            : null;
        return Padding(
          // One line of height above the tab chips, not a card: the money tab
          // is three numbers and nothing else, and the capsule it used to be
          // cost a row of them.
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // no period running: the day has not started, or it has closed.
              // Either way the only true thing to say is that it is not on
              if (!shift.isOpen)
                _StartLine(busy: viewModel.busy, onTap: viewModel.startShift)
              else ...[
                _Pill(
                  online: online,
                  busy: viewModel.busy,
                  onTap: () => _tap(context),
                ),
                if (open != null)
                  RiderShiftCaption(
                    startedAt: shift.startedAt,
                    locale: Localizations.localeOf(context).languageCode,
                    onTap: open,
                  ),
                // what the app does with the position, under the pill, only
                // while there is a position to send
                if (online)
                  RiderLocationCaption(
                    consent: RiderLocationScope.consentOf(context),
                  ),
              ],
              if (notice != null) ...[
                const SizedBox(height: AppSpacing.sm),
                RiderNotice(message: notice),
                if (viewModel.refusalIsHidden) ...[
                  const SizedBox(height: AppSpacing.sm),
                  RiderNotice(
                    message: canCallSupport
                        ? l10n.riderUnfinishedHidden
                        : l10n.riderUnfinishedHiddenNoSupport,
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: AppSize.primaryAction,
                  child: AppButton(
                    label: l10n.riderOk,
                    kind: AppButtonKind.secondary,
                    onPressed: viewModel.clearNotice,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// "Not on shift" and the action that starts the day. The whole line is the tap
/// target, the same shape as the pill under it, so the control does not change
/// size or place between the two states.
class _StartLine extends StatelessWidget {
  const _StartLine({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: busy ? null : onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
          child: Row(
            children: [
              if (busy)
                const AppSpinner()
              else
                const Icon(
                  Icons.play_circle_outline,
                  color: AppColors.textPrimary,
                ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.riderShiftNotOn,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                l10n.riderShiftStart,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.online, required this.busy, required this.onTap});

  final bool online;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final ink = online ? AppColors.success : AppColors.textPrimary;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: busy ? null : onTap,
        child: ConstrainedBox(
          // One line, and the line itself is the tap target: 48 is the smallest
          // target the design system allows, and the whole line takes the tap,
          // so there is no box drawn around it to explain that it is tappable.
          constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
          child: Row(
            children: [
              if (busy)
                const AppSpinner()
              else
                Icon(
                  online ? Icons.check_circle : Icons.pause_circle_outline,
                  color: ink,
                ),
              const SizedBox(width: AppSpacing.sm),
              // The state is the word on the line, not a banner: a full-width
              // green slab said "online" as loudly as the primary action and
              // pushed the orders below the fold.
              Expanded(
                child: Text(
                  online ? l10n.riderOnline : l10n.riderOffline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium?.copyWith(
                    color: ink,
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
              ),
              if (online) ...[
                const SizedBox(width: AppSpacing.sm),
                Text(
                  l10n.riderGoOffline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The online status could not be read. Says so and offers the retry: a
/// failed read must never look like nothing happened.
class _UnknownPill extends StatelessWidget {
  const _UnknownPill({required this.reading, required this.onTap});

  final bool reading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return Semantics(
      button: true,
      child: Material(
        color: AppColors.surface,
        shape: const StadiumBorder(
          side: BorderSide(color: AppColors.fieldBorder),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: reading ? null : onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSize.primaryAction),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (reading)
                    const AppSpinner()
                  else
                    const Icon(Icons.cloud_off_rounded),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      l10n.riderPresenceUnknown,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge
                          ?.copyWith(fontWeight: AppFontWeights.emphasis),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
