import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/orders_localizations.dart';
import '../domain/order_tracking.dart';
import 'order_labels.dart';
import 'widgets/meta_line.dart';
import 'order_tracking_view_model.dart';
import 'widgets/cancel_row.dart';
import 'widgets/order_money_card.dart';
import 'widgets/part_tabs.dart';
import 'widgets/not_coming_line.dart';
import 'widgets/part_timeline.dart';
import 'widgets/scheduled_for_line.dart';
import 'widgets/tracking_part_card.dart';
import 'widgets/tracking_skeleton.dart';

/// What the tracking screen shows, as one widget.
///
/// It draws the view model's state and forwards events; every decision behind
/// the screen - which part leads, whether cancel is open, which cash notes to
/// offer - is already made by the view model or the detail it holds. Split out
/// of the screen so the screen keeps to its frame, its app bar and its
/// navigation, and so the next addition to this body does not land in a file
/// that is already at the line cap.
class OrderTrackingBody extends StatelessWidget {
  const OrderTrackingBody({
    required this.detail,
    required this.viewModel,
    required this.onCancel,
    this.call,
    this.help,
    super.key,
  });

  /// The order, or null while the first read is in flight.
  final OrderTrackingDetail? detail;

  final OrderTrackingViewModel viewModel;

  /// Asks the customer to confirm, then cancels.
  final VoidCallback onCancel;

  /// Dials the support number; null keeps the control off the screen.
  final VoidCallback? call;

  /// Opens WhatsApp to the support number; null keeps it off.
  final VoidCallback? help;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    if (viewModel.failed) {
      return AppErrorState(
        message: viewModel.offline ? l10n.offlineError : l10n.loadError,
        art: viewModel.offline ? AppStateArt.offline : AppStateArt.error,
        retryLabel: l10n.retry,
        onRetry: viewModel.retry,
      );
    }
    if (viewModel.isEmpty || (detail?.parts.isEmpty ?? false)) {
      return AppEmptyState(
        title: l10n.trackingEmptyTitle,
        message: l10n.trackingEmptyMessage,
        actionLabel: l10n.trackingEmptyAction,
        onAction: () => Navigator.of(context).maybePop(),
      );
    }
    // Deliberately not behind AppSkeletonGate, unlike the other skeletons:
    // this screen shows a live window rather than a fetch, so holding the
    // placeholder would misrepresent how fresh the data is.
    // the read is in hand: every line below is about a real order
    final order = detail;
    if (order == null) return const TrackingSkeleton();
    final languageCode = Localizations.localeOf(context).languageCode;
    final textTheme = Theme.of(context).textTheme;
    final selected = order.parts[viewModel.selectedPart];
    final total = l10n.moneyAmount(
      AppNumberFormat.egpFromPiasters(order.totalPiasters, languageCode),
      l10n.currencyEgp,
    );
    return AppContentWidth(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          // the delivered beat: the success art plays once and rests. The
          // slot stays in the tree either way, so the headline below keeps
          // its element (and its cross-fade) when the art appears.
          Padding(
            padding: EdgeInsets.only(
              bottom: order.allDelivered ? AppSpacing.sm : 0.0,
            ),
            child: order.allDelivered
                ? const Center(child: AppStateArtView(art: AppStateArt.success))
                : const SizedBox.shrink(),
          ),
          // the headline cross-fades when the order moves to a new step.
          // The default layout centers its stack child, which would nudge
          // the headline off the start edge; keep it where the text was.
          AnimatedSwitcher(
            duration: AppMotion.resolve(context, AppMotion.statusCrossFade),
            layoutBuilder: (current, previous) => Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [...previous, ?current],
            ),
            // live region, keyed on the wrapper so it still cross-fades
            child: Semantics(
              key: ValueKey(order.headlinePart.currentStep.code),
              container: true,
              liveRegion: true,
              child: Text(
                trackingStepLabel(l10n, order.headlinePart.currentStep),
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: AppFontWeights.emphasis,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          MetaLine(
            text: l10n.activeOrderMeta(
              vendorCountText(l10n, order.vendorCount, languageCode),
              itemCountText(l10n, order.itemCount, languageCode),
              total,
            ),
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          // The headline above names one bag, and which one is a decision
          // (headlinePart): a refused bag leads. Saying whose bag it is keeps
          // that decision on the screen - and with two bags refused it is the
          // only thing that says which food is not coming.
          if (order.headlineNamesOneBag) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.headlineBagNote(
                order.headlinePart.vendorName(languageCode),
              ),
              key: const Key('order_headline_bag'),
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
          // What the customer asked for, said back to them (0232). The
          // tracking screen is where they check what the kitchen and the rider
          // were told, so it is their words and not a summary of them.
          if (order.note != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.orderNoteLabel,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            AppBidiText(order.note!, style: textTheme.bodyMedium),
          ],
          // when a scheduled order is for (0352)
          if (order.scheduledFor != null) ...[
            const SizedBox(height: AppSpacing.sm),
            ScheduledForLine(
              at: order.scheduledFor!,
              languageCode: languageCode,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          // the estimate is for an order still moving. The server answers null
          // once every bag is finished, but the screen says so on its own side
          // too: a line about a delivered order is a line nobody should draw.
          if (!order.isOver && order.eta(languageCode) != null) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.estimatedTimeLabel,
                      style: textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    order.eta(languageCode)!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          for (final part in order.parts) ...[
            TrackingPartCard(part: part),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (order.parts.length > 1)
            PartTabs(
              labels: [
                for (final part in order.parts) part.vendorName(languageCode),
              ],
              selected: viewModel.selectedPart,
              onSelected: viewModel.selectPart,
            ),
          const SizedBox(height: AppSpacing.md),
          PartTimeline(part: selected),
          // The food that is not coming, said in one line, and only when there
          // is any. It sits under the tracker and above the money: what
          // happened first, then what the order costs now. It is a sentence,
          // not a card - the bags above already carry the pill and the shop's
          // own money - and nothing above or below it moved, which is the
          // whole point of this shape (Ali, 30 Dec 2026).
          if (order.partsNotComing.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            NotComingLine(order: order),
          ],
          const SizedBox(height: AppSpacing.md),
          // What the order costs and how it gets paid; every number on it is
          // the server's, and the card itself decides which shape it may draw.
          OrderMoneyCard(
            detail: order,
            options: viewModel.cashOptions,
            selected: viewModel.selectedCash,
            selectedIndex: viewModel.selectedCashIndex,
            onSelect: viewModel.selectCash,
          ),
          const SizedBox(height: AppSpacing.sm),
          // A finished order (delivered, cancelled, rejected) has nothing
          // left to cancel, so the row is not there at all: the headline
          // above already says where the order ended. Leaving it in put
          // a line about who has the order on the only line of a cancelled
          // one.
          if (!order.isOver)
            CancelRow(
              available: viewModel.cancelAvailable,
              cancelling: viewModel.cancelling,
              failed: viewModel.cancelFailed,
              // one bag with a rider is enough: the row names the bag, not a
              // shop, because a shop is not what closed it (0363)
              riderHasIt: order.parts.any((p) => p.isWithRider),
              refusal: viewModel.cancelRefusal,
              onCancel: onCancel,
            ),
          const SizedBox(height: AppSpacing.md),
          // Call and WhatsApp reach the same number the dashboard sets; a
          // row with neither action draws nothing at all
          AppContactActions(
            callLabel: l10n.supportCall,
            whatsAppLabel: l10n.supportWhatsApp,
            onCall: call,
            onWhatsApp: help,
          ),
        ],
      ),
    );
}
}
