import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import 'rider_location_caption.dart';
import 'rider_location_consent_view_model.dart';
import 'rider_location_scope.dart';
import 'rider_location_sheet.dart';
import 'rider_notice.dart';
import 'rider_presence_view_model.dart';
import 'rider_refusal_text.dart';
import 'rider_stacked_dialog.dart';

/// The online pill and the line under it. The pill only ever shows state the
/// server accepted; a refusal or a failed write shows its sentence and one OK.
class RiderOnlineHeader extends StatelessWidget {
  const RiderOnlineHeader({
    required this.viewModel,
    required this.canCallSupport,
    super.key,
  });

  final RiderPresenceViewModel viewModel;
  final bool canCallSupport;

  Future<void> _tap(BuildContext context) async {
    final vm = viewModel;
    if (vm.busy || vm.online == null) return;
    if (vm.online == false) {
      // the sheet first, then the system prompt, then online. Going online is
      // what starts the position loop, so the two are one tap.
      final consent = RiderLocationScope.consentOf(context);
      final reporter = RiderLocationScope.reporterOf(context);
      // nothing is asked on a build with no writer: there would be nothing to
      // explain and no position to send
      if (reporter != null) await _askLocation(context, consent);
      await vm.goOnline();
      if (vm.online == true) await reporter?.start();
      return;
    }
    if (!vm.needsConfirmToGoOffline) return vm.goOffline();
    final l10n = RiderLocalizations.of(context);
    final stay = await showRiderStackedDialog(
      context,
      title: l10n.riderOfflineTitle,
      body: l10n.riderOfflineBody,
      primaryLabel: l10n.riderStayOnline,
      secondaryLabel: l10n.riderTakeBreak,
    );
    // false is "Yes, take a break"; null (outside tap, back) changes nothing
    if (stay == false) await vm.goOffline();
  }

  /// The one sheet, then the phone's own dialog. Nothing is asked when the
  /// phone can no longer be asked: the caption says what is off instead.
  Future<void> _askLocation(
    BuildContext context,
    RiderLocationConsentViewModel? consent,
  ) async {
    if (consent == null) return;
    await consent.load();
    if (!context.mounted || !consent.canAsk) return;
    final go = await AppBottomSheet.show<bool>(
      context,
      child: const RiderLocationSheet(),
    );
    if (go ?? false) await consent.ask();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final online = viewModel.online;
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
        if (online == null && viewModel.loadFailed) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: _UnknownPill(
              reading: viewModel.reading,
              onTap: viewModel.load,
            ),
          );
        }
        if (online == null) return const SizedBox.shrink();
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
              _Pill(
                online: online,
                busy: viewModel.busy,
                onTap: () => _tap(context),
              ),
              // what the app does with the position, under the pill, only
              // while there is a position to send
              if (online)
                RiderLocationCaption(
                  consent: RiderLocationScope.consentOf(context),
                ),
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
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: AppFontWeights.emphasis,
                      ),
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
