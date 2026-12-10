import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';
import 'rider_drop_off_section.dart';
import 'rider_order_hero.dart';
import 'rider_order_sections.dart';
import 'rider_order_view_model.dart';
import 'rider_stacked_dialog.dart';

/// One delivery: where to pick up, who to deliver to, what is in the bag, the
/// cash and the delivery fee, and the one button for the next step. Pops with
/// true when something changed, so the list behind it reloads.
class RiderOrderScreen extends StatefulWidget {
  const RiderOrderScreen({
    required this.order,
    required this.actions,
    required this.onCall,
    this.onOpenMaps,
    super.key,
  });

  final RiderOrder order;
  final RiderOrderActions actions;

  /// Dials a phone number; null hides the call buttons.
  final void Function(String phone)? onCall;

  /// Opens a link in the device's maps app; null hides the maps buttons, so a
  /// build with no launcher shows the address as text only.
  final void Function(Uri link)? onOpenMaps;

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
        _ => l10n.riderStatusOther,
      };

  String _label(RiderLocalizations l10n, String action) => switch (action) {
    'picked_up' => l10n.riderActionPickedUp,
    'on_the_way' => l10n.riderActionOnTheWay,
    _ => l10n.riderActionDelivered,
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
  };

  /// The three cards of one order, in the order of the work: the pickup with
  /// the bag in it, the money, and the drop-off. Past pickup the drop-off
  /// moves to the top, because from there the door is what is left to do.
  List<Widget> _cards(RiderOrder order, {required bool pastPickup}) {
    final pickup = OrderGroup(
      blocks: [
        PickupSection(
          order: order,
          onCall: widget.onCall,
          onOpenMaps: widget.onOpenMaps,
        ),
        // The bag sits inside the pickup card: checking it against what the
        // counter hands over is the job at that door.
        ItemsSection(order: order),
      ],
    );
    final cash = CashSection(order: order);
    final dropOff = DropOffSection(
      order: order,
      onCall: widget.onCall,
      onOpenMaps: widget.onOpenMaps,
      locked: !pastPickup,
    );
    return pastPickup ? [dropOff, cash, pickup] : [pickup, cash, dropOff];
  }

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

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final order = _viewModel.order;
        final action = _viewModel.nextAction;
        final canDrop = _viewModel.canDrop;
        final pastPickup = _viewModel.pastPickup;
        final problem = _problem(l10n);
        return PopScope<bool>(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) Navigator.of(context).pop(_viewModel.changed);
          },
          child: Scaffold(
            // No title: the order number is the hero of the body now, at the
            // size a rider reads out to a counter, and repeating it up here in
            // the app bar's small centred line is the stutter Ali flagged (9
            // Dec). The bar keeps the way back and whatever actions it gains.
            appBar: AppAppBar(title: ''),
            body: ListView(
              // Extra room at the bottom so the last line can be scrolled
              // clear of the pinned action instead of ending under it.
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              children: [
                // The number, the restaurant and the distance first: what a
                // rider reads out at the counter before he touches anything.
                RiderOrderHero(order: order),
                const SizedBox(height: AppSpacing.md),
                // The step, at a glance, before any detail: which half of the
                // job this is and how far it has run.
                _StepStrip(
                  label: _statusLabel(l10n, order.status),
                  progress: _viewModel.progress,
                ),
                const SizedBox(height: AppSpacing.md),
                // The three cards in the order of the work: the pickup and the
                // bag, the money, the drop-off. Past pickup the drop-off leads,
                // because from there the door is the job.
                for (final card in _cards(order, pastPickup: pastPickup)) ...[
                  card,
                  const SizedBox(height: AppSpacing.xs),
                ],
              ],
            ),
            // An order he carries but cannot move yet (an admin can put him on
            // one the kitchen has not finished) has no step button, so the bar
            // stands for the way out alone rather than disappearing.
            bottomNavigationBar: action == null && !canDrop
                ? null
                : SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (problem != null)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: Text(
                                problem,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          // The one action on the screen, pinned above the
                          // safe area at the primary height: a rider standing
                          // in a shop never scrolls to find it.
                          if (action != null)
                            SizedBox(
                              height: AppSize.primaryAction,
                              child: AppButton(
                                label: _label(l10n, action),
                                loading: _viewModel.busy,
                                onPressed: _viewModel.busy
                                    ? null
                                    : () => _advance(l10n, action),
                              ),
                            ),
                          // The way out sits under the step, quiet and last: it
                          // is the rare move, and it is never the one a thumb
                          // lands on by accident. Past pickup there is no way
                          // out but support, so the action goes away and the
                          // line that replaces it says where to go - once, in
                          // the error colour when the server has just refused,
                          // quietly otherwise.
                          if (canDrop)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpacing.xs,
                              ),
                              child: AppButton(
                                label: l10n.riderDropAction,
                                kind: AppButtonKind.text,
                                onPressed: _viewModel.busy
                                    ? null
                                    : () => _drop(l10n),
                              ),
                            )
                          else if (pastPickup && problem == null)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpacing.xs,
                              ),
                              child: Text(
                                l10n.riderDropCallSupport,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}

/// The order's step as one line: the status word, and a bar that shows how far
/// the delivery has run. Colour is never the only signal, so the word is always
/// there beside the bar.
class _StepStrip extends StatelessWidget {
  const _StepStrip({required this.label, required this.progress});

  final String label;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AppStatusPill(label: label, tone: AppStatusTone.inProgress),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: AppSpacing.xs,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}
