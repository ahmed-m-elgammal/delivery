import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';
import 'rider_order_actions_bar.dart';
import 'rider_order_sections.dart';
import 'rider_stops_map.dart';
import 'rider_order_view_model.dart';
import 'rider_refusal_sheet.dart';
import 'rider_report_sheet.dart';
import 'rider_stacked_dialog.dart';

/// One delivery: where to pick up, who to deliver to, what is in the bag, the
/// cash and the delivery fee, and the one step for this stage. Pops with true
/// when something changed, so the list behind it reloads.
class RiderOrderScreen extends StatefulWidget {
  const RiderOrderScreen({
    required this.order,
    required this.actions,
    required this.onCall,
    this.onOpenMaps,
    this.onHelp,
    super.key,
  });

  final RiderOrder order;
  final RiderOrderActions actions;

  /// Dials a phone number; null hides the call buttons.
  final void Function(String phone)? onCall;

  /// Opens a link in the device: the stop's route in its maps app, and the
  /// `wa.me` chat beside the call button. Null hides the route and WhatsApp
  /// buttons, so a build with no launcher shows the address as text only.
  final void Function(Uri link)? onOpenMaps;

  /// Opens a chat with support about this order; null hides the help button in
  /// the app bar and the row in the report sheet.
  final VoidCallback? onHelp;

  @override
  State<RiderOrderScreen> createState() => _RiderOrderScreenState();
}

class _RiderOrderScreenState extends State<RiderOrderScreen> {
  late final RiderOrderViewModel _viewModel = RiderOrderViewModel(
    order: widget.order,
    actions: widget.actions,
  );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// Closes with whether anything moved, so the list knows to reload. The back
  /// arrow and the system gesture take the same path.
  void _close() => Navigator.of(context).pop(_viewModel.changed);

  /// The delivered confirmation. No server sends the figure yet, so it names
  /// the food and the fee as two amounts and says the fee is taken once, rather
  /// than telling the rider a total nobody has computed. When a migration
  /// starts sending it, the confirmation names that one amount, and keeps the
  /// two-amount form while another part could be delivered first and take the
  /// fee.
  String _confirmBody(RiderLocalizations l10n) {
    final order = _viewModel.order;
    final locale = Localizations.localeOf(context).languageCode;
    String egp(int p) =>
        l10n.riderAmountEgp(AppNumberFormat.egpFromPiasters(p, locale));
    // A prepaid order has nothing to confirm collecting, so it gets its own
    // body: passing a zero into the cash wording would print "collect 0 EGP".
    if (!order.collectsAtDoor) return l10n.riderDeliveredConfirmBodyPrepaid;
    final total = order.cashToCollectPiasters;
    return total != null
        ? l10n.riderDeliveredConfirmBody(egp(total))
        : l10n.riderDeliveredConfirmBodyFeeOpen(
            egp(order.cashPiasters),
            egp(order.deliveryFeePiasters),
          );
  }

  /// The step word the server's status maps to. A step the app has no label
  /// for says "In progress" rather than guessing.
  String _statusLabel(RiderLocalizations l10n, String status) =>
      switch (status) {
        'accepted' => l10n.riderStatusAccepted,
        'ready' => l10n.riderStatusReady,
        'picked_up' => l10n.riderStatusPickedUp,
        'on_the_way' => l10n.riderStatusOnTheWay,
        'delivered' => l10n.riderStatusDelivered,
        'cancelled' => l10n.riderStatusCancelled,
        'rejected' => l10n.riderStatusRejected,
        'refused' => l10n.riderStatusRefused,
        _ => l10n.riderStatusOther,
      };

  /// The pill's colour for the same step. It is never the only signal: the
  /// words are always beside it, and the steps below spell out the same thing.
  AppStatusTone _tone(String status) => switch (status) {
    'accepted' || 'ready' => AppStatusTone.warning,
    'picked_up' || 'on_the_way' => AppStatusTone.inProgress,
    'delivered' => AppStatusTone.success,
    'cancelled' || 'rejected' || 'refused' => AppStatusTone.danger,
    _ => AppStatusTone.neutral,
  };

  /// What the swipe under the screen says it will do.
  String _swipeLabel(RiderLocalizations l10n, String action) =>
      switch (action) {
        'picked_up' => l10n.riderSwipePickedUp,
        'on_the_way' => l10n.riderSwipeOnTheWay,
        _ => l10n.riderSwipeDelivered,
      };

  Future<void> _advance(RiderLocalizations l10n, String action) async {
    if (action == 'delivered') {
      final ok = await AppDialog.show<bool>(
        context,
        title: l10n.riderDeliveredConfirmTitle,
        body: _confirmBody(l10n),
        actions: [
          AppButton(
            label: l10n.riderCancel,
            kind: AppButtonKind.text,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          AppButton(
            label: l10n.riderConfirm,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      );
      if (ok != true) return;
    }
    final moved = await _viewModel.advance();
    if (moved && _viewModel.nextAction == null && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  String? _problem(RiderLocalizations l10n) => switch (_viewModel.problem) {
    RiderStepProblem.none => null,
    RiderStepProblem.wrongStep => l10n.riderStepWrong,
    RiderStepProblem.notYours => l10n.riderStepNotYours,
    RiderStepProblem.afterPickup => l10n.riderDropCallSupport,
    RiderStepProblem.failed => l10n.riderStepFailed,
    RiderStepProblem.alreadyRefused => l10n.riderRefuseAlreadyRecorded,
    RiderStepProblem.refusalNotAllowed => l10n.riderRefuseNotAllowed,
  };

  /// The way out of a job he cannot do. The dialog's filled button is the safe
  /// choice, as it is for going offline: nothing changes unless he taps the
  /// outlined one, and a tap outside or back returns null, which is also
  /// nothing.
  Future<void> _drop(RiderLocalizations l10n) async {
    final handedBack = await showRiderStackedDialog(
      context,
      title: l10n.riderDropTitle,
      body: l10n.riderDropBody,
      primaryLabel: l10n.riderDropStay,
      secondaryLabel: l10n.riderDropConfirm,
    );
    if (handedBack != false) return;
    final done = await _viewModel.drop();
    if (done && mounted) Navigator.of(context).pop(true);
  }

  /// The customer refused the food. Two taps before anything is sent: the
  /// reason, then a confirmation that says what it does, because a refusal ends
  /// the order for this bag.
  Future<void> _refuse(RiderLocalizations l10n) async {
    final reason = await showRiderRefusalSheet(context);
    if (!mounted || reason == null) return;
    final confirmed = await showRiderStackedDialog(
      context,
      title: l10n.riderRefuseConfirmTitle,
      body: l10n.riderRefuseConfirmBody(riderRefusalReasonLabel(l10n, reason)),
      primaryLabel: l10n.riderRefuseKeep,
      secondaryLabel: l10n.riderRefuseConfirm,
    );
    if (confirmed != false) return;
    final done = await _viewModel.refuse(reason);
    if (done && mounted) Navigator.of(context).pop(true);
  }

  /// The flag: the moves this screen can actually make when something is wrong.
  Future<void> _report(RiderLocalizations l10n) async {
    final choice = await showRiderReportSheet(
      context,
      canDrop: _viewModel.canDrop,
      canHelp: widget.onHelp != null,
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case RiderReportChoice.drop:
        await _drop(l10n);
      case RiderReportChoice.help:
        widget.onHelp?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final order = _viewModel.order;
        final action = _viewModel.nextAction;
        final problem = _problem(l10n);
        // Past the line, handing the order back is a support call: the action
        // is not drawn at all, so nothing here can only fail.
        final supportLine =
            !_viewModel.canDrop && _viewModel.pastPickup && problem == null
            ? l10n.riderDropCallSupport
            : null;
        return PopScope<bool>(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _close();
          },
          child: Scaffold(
            appBar: AppAppBar(
              title: l10n.riderOrderNumber(order.number),
              leading: Tooltip(
                message: l10n.riderBackAction,
                child: AppIconButton(
                  icon: Icons.arrow_back_rounded,
                  onTap: _close,
                ),
              ),
              actions: [
                if (widget.onHelp != null)
                  Tooltip(
                    message: l10n.riderHelpAction,
                    child: AppIconButton(
                      icon: Icons.headset_mic_rounded,
                      onTap: widget.onHelp,
                    ),
                  ),
                Tooltip(
                  message: l10n.riderReportAction,
                  child: AppIconButton(
                    icon: Icons.flag_rounded,
                    onTap: () => _report(l10n),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
            ),
            body: ListView(
              // Extra room at the bottom so the last line can be scrolled
              // clear of the pinned swipe instead of ending under it.
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              children: [
                // The state first, at the size it deserves, with the three
                // steps under it: where this bag is, in words, without a bar
                // that shows a fraction of nothing.
                Row(
                  children: [
                    AppStatusPill(
                      label: _statusLabel(l10n, order.status),
                      tone: _tone(order.status),
                      size: AppStatusSize.large,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                AppStepTracker(
                  steps: [
                    l10n.riderStepToRestaurant,
                    l10n.riderStepPickedUp,
                    l10n.riderStepDelivered,
                  ],
                  done: _viewModel.stepsDone,
                  active: _viewModel.stepActive,
                ),
                const SizedBox(height: AppSpacing.md),
                CashSection(order: order),
                // Where the two ends are, together: the same two pins the two
                // cards below carry one at a time, drawn on the map file the
                // customer side already ships. Nothing here changes a step,
                // the money or a button; the Directions buttons stay in the
                // cards they belong to.
                RiderStopsMap(order: order),
                PickupSection(
                  order: order,
                  onCall: widget.onCall,
                  onOpenMaps: widget.onOpenMaps,
                ),
                CustomerSection(
                  order: order,
                  onCall: widget.onCall,
                  onOpenMaps: widget.onOpenMaps,
                ),
                ItemsSection(order: order),
                // The customer refused the food. Drawn only where the server
                // would accept it (at the door, with the food), so the control
                // can never be offered where it can only fail.
                if (_viewModel.canRefuse) ...[
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: l10n.riderRefuseAction,
                    kind: AppButtonKind.text,
                    onPressed: () => _refuse(l10n),
                  ),
                ],
              ],
            ),
            bottomNavigationBar: RiderOrderActionsBar(
              swipeLabel: action == null ? null : _swipeLabel(l10n, action),
              busy: _viewModel.busy,
              problem: problem,
              supportLine: supportLine,
              onConfirmed: () {
                if (action != null) _advance(l10n, action);
              },
            ),
          ),
        );
      },
    );
  }
}
