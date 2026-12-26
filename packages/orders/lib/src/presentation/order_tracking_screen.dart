import 'package:core/core.dart';
import 'package:help/help.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/orders_localizations.dart';
import '../domain/order_live_updates.dart';
import '../domain/order_tracking.dart';
import '../domain/orders_repository.dart';
import 'order_labels.dart';
import 'order_tracking_view_model.dart';
import 'widgets/cancel_row.dart';
import 'widgets/part_tabs.dart';
import 'widgets/part_timeline.dart';
import 'widgets/tracking_part_card.dart';
import 'widgets/tracking_skeleton.dart';

/// Order tracking screen (wireframe 4-tracking, tasks 5.12): big
/// status line, meta, estimate, one card per vendor part, vendor tabs
/// and the step timeline, all drawn from the status config. Help and Call
/// (tasks 5.13) reach Ali's own number with the order number in the message,
/// by call or WhatsApp, from the `help_whatsapp_number` setting (rules-v1
/// 6.2). A build whose dashboard has no number draws neither control rather
/// than a dead one.
class OrderTrackingScreen extends StatefulWidget {
  const OrderTrackingScreen({
    required this.repository,
    this.viewModel,
    this.onOpenLink,
    super.key,
  });

  /// The orders seam from the composition root (single-instance rule).
  final OrdersRepository repository;

  /// Test hook; null creates the real view model.
  final OrderTrackingViewModel? viewModel;

  /// Opens an external link (WhatsApp); the composition root owns the
  /// launcher. Null keeps Help disabled.
  final void Function(Uri link)? onOpenLink;

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  late final OrderTrackingViewModel _viewModel;
  bool _ownsViewModel = false;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        OrderTrackingViewModel(
          repository: widget.repository,
          // the repository pushes live order changes when it can
          live: widget.repository is LiveOrderSource
              ? widget.repository as LiveOrderSource
              : null,
        );
    _viewModel.addListener(_onStepChanged);
    _viewModel.load();
  }

  /// The last step shown, so a status change buzzes once (tasks 5.21).
  String? _lastStepCode;

  /// Plays the impact haptic when the headline part moves to a new step; a
  /// refresh that changed nothing stays silent.
  void _onStepChanged() {
    final detail = _viewModel.detail;
    if (detail == null || detail.parts.isEmpty) return;
    final code = detail.headlinePart.currentStep.code;
    final previous = _lastStepCode;
    _lastStepCode = code;
    if (previous != null && previous != code) AppHaptic.impact.fire();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onStepChanged);
    // dispose only self-created view models, never injected ones
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  Future<void> _confirmCancel(OrdersLocalizations l10n) async {
    final confirmed = await AppDialog.show<bool>(
      context,
      title: l10n.cancelConfirmTitle,
      body: l10n.cancelConfirmBody,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancelConfirmNo),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.cancelConfirmYes),
        ),
      ],
    );
    if (confirmed ?? false) await _viewModel.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    // the whole scaffold listens: the app-bar title needs the order id
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final detail = _viewModel.detail;
        final actions = supportActions(
          contacts: detail?.support ?? const SupportContacts.none(),
          message: detail == null
              ? ''
              : l10n.helpWhatsAppMessage(detail.displayId),
          open: widget.onOpenLink,
        );
        final call = actions.call;
        final help = actions.whatsApp;
        return Scaffold(
          appBar: AppAppBar(
            title: detail == null
                ? l10n.ordersTitle
                : l10n.trackingTitle(detail.displayId),
            actions: [
              // the app bar is the one place a customer can reach without
              // scrolling, so both controls are here and in the body
              if (call != null)
                AppIconButton(
                  icon: Icons.call_rounded,
                  label: l10n.supportCall,
                  onTap: call,
                ),
              if (help != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                  child: AppButton(
                    label: l10n.helpLabel,
                    kind: AppButtonKind.secondary,
                    onPressed: help,
                  ),
                ),
            ],
          ),
          body: _body(context, l10n, detail, call: call, help: help),
        );
      },
    );
  }

  Widget _body(
    BuildContext context,
    OrdersLocalizations l10n,
    OrderTrackingDetail? detail, {
    VoidCallback? call,
    VoidCallback? help,
  }) {
    if (_viewModel.failed) {
      return AppErrorState(
        message: _viewModel.offline ? l10n.offlineError : l10n.loadError,
        art: _viewModel.offline ? AppStateArt.offline : AppStateArt.error,
        retryLabel: l10n.retry,
        onRetry: _viewModel.retry,
      );
    }
    if (_viewModel.isEmpty || (detail != null && detail.parts.isEmpty)) {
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
    if (detail == null) return const TrackingSkeleton();
    final languageCode = Localizations.localeOf(context).languageCode;
    final textTheme = Theme.of(context).textTheme;
    final selected = detail.parts[_viewModel.selectedPart];
    final total = l10n.moneyAmount(
      AppNumberFormat.egpFromPiasters(detail.totalPiasters, languageCode),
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
              bottom: detail.allDelivered ? AppSpacing.sm : 0.0,
            ),
            child: detail.allDelivered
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
              key: ValueKey(detail.headlinePart.currentStep.code),
              container: true,
              liveRegion: true,
              child: Text(
                trackingStepLabel(l10n, detail.headlinePart.currentStep),
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: AppFontWeights.emphasis,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.activeOrderMeta(
              vendorCountText(l10n, detail.vendorCount, languageCode),
              itemCountText(l10n, detail.itemCount, languageCode),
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
          if (detail.headlineNamesOneBag) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.headlineBagNote(
                detail.headlinePart.vendorName(languageCode),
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
          if (detail.note != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.orderNoteLabel,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            AppBidiText(detail.note!, style: textTheme.bodyMedium),
          ],
          // When a scheduled order is for (0352). The customer picked this
          // time, so the screen says it back in the app's own clock format,
          // never a hand-built string.
          if (detail.scheduledFor != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  color: AppColors.primary,
                  size: AppIconSize.meta,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  l10n.scheduledFor(
                    AppDateFormat.time(
                      detail.scheduledFor!.toLocal(),
                      languageCode,
                    ),
                  ),
                  key: const Key('order_scheduled_for'),
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          // the estimate is for an order still moving. The server answers null
          // once every bag is finished, but the screen says so on its own side
          // too: a line about a delivered order is a line nobody should draw.
          if (!detail.isOver && detail.eta(languageCode) != null) ...[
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
                    detail.eta(languageCode)!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          for (final part in detail.parts) ...[
            TrackingPartCard(part: part),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (detail.parts.length > 1)
            PartTabs(
              labels: [
                for (final part in detail.parts) part.vendorName(languageCode),
              ],
              selected: _viewModel.selectedPart,
              onSelected: _viewModel.selectPart,
            ),
          const SizedBox(height: AppSpacing.md),
          PartTimeline(part: selected),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Text(l10n.itemsAndTotal, style: textTheme.titleSmall),
                ),
                Text(total, style: textTheme.titleSmall),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          // A finished order (delivered, cancelled, rejected) has nothing
          // left to cancel, so the row is not there at all: the headline
          // above already says where the order ended. Leaving it in put
          // "Not available once every vendor accepts or the cancel time is
          // over" on the only line of a cancelled order.
          if (!detail.isOver)
            CancelRow(
              available: _viewModel.cancelAvailable,
              cancelling: _viewModel.cancelling,
              windowMinutes: detail.cancelWindowMin,
              failed: _viewModel.cancelFailed,
              onCancel: () => _confirmCancel(l10n),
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
