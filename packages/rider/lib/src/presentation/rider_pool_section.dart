import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_pool.dart';
import 'rider_pool_card.dart';
import 'rider_pool_view_model.dart';

/// The open pool above the rider's own deliveries: every order waiting for a
/// rider, nearest first. Owns its view model so a failed pool read never takes
/// the assigned list down; a claim that lands calls [onClaimed] so the home
/// list re-reads.
class RiderPoolSection extends StatefulWidget {
  const RiderPoolSection({
    required this.pool,
    required this.onClaimed,
    this.pushOrder,
    super.key,
  });

  final RiderPoolRepository pool;
  final Future<void> Function() onClaimed;

  /// The order a tapped pool push named. The section reads the pool and points
  /// at that card, or says the order has gone.
  final ValueNotifier<String?>? pushOrder;

  @override
  State<RiderPoolSection> createState() => _RiderPoolSectionState();
}

class _RiderPoolSectionState extends State<RiderPoolSection> {
  late final RiderPoolViewModel _viewModel = RiderPoolViewModel(
    pool: widget.pool,
  );

  @override
  void initState() {
    super.initState();
    _viewModel.start();
    widget.pushOrder?.addListener(_focusPushed);
    _focusPushed();
  }

  @override
  void dispose() {
    widget.pushOrder?.removeListener(_focusPushed);
    _viewModel.dispose();
    super.dispose();
  }

  /// A push names an order he may take: look for it once and keep pointing at
  /// it. One open per id, so a rebuild cannot repeat it.
  void _focusPushed() {
    final id = widget.pushOrder?.value;
    if (id == null) return;
    widget.pushOrder?.value = null;
    _viewModel.focus(id);
  }

  Future<void> _claim(RiderPoolOrder order) async {
    final taken = await _viewModel.claim(order.orderId);
    if (taken) await widget.onClaimed();
  }

  String? _failureText(RiderLocalizations l10n, PoolClaimFailure? f) =>
      switch (f) {
        null => null,
        PoolClaimFailure.taken => l10n.riderPoolTaken,
        PoolClaimFailure.capReached => l10n.riderPoolAtCap,
        PoolClaimFailure.offline => l10n.riderPoolOffline,
        PoolClaimFailure.vendorRider => l10n.riderPoolVendorRider,
        PoolClaimFailure.failed => l10n.riderPoolFailed,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final vm = _viewModel;
        if (vm.status == RiderPoolStatus.notARider ||
            vm.status == RiderPoolStatus.signedOut) {
          return const SizedBox.shrink();
        }
        if (vm.status == RiderPoolStatus.vendorRider) {
          return _Note(text: l10n.riderPoolVendorRider);
        }
        final now = vm.serverTime;
        final failure = _failureText(l10n, vm.claimFailure);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.xs,
                bottom: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.riderPoolTitle,
                      style: text.titleMedium?.copyWith(
                        fontWeight: AppFontWeights.emphasis,
                      ),
                    ),
                  ),
                  // The count as a mark, not as a second sentence: the heading
                  // already says what these are, so "{count} open" repeated the
                  // word and pushed the heading off centre.
                  if (vm.orders.isNotEmpty)
                    AppStatusPill(
                      label: AppNumberFormat.integer(
                        vm.orders.length,
                        Localizations.localeOf(context).languageCode,
                      ),
                      tone: AppStatusTone.neutral,
                    ),
                ],
              ),
            ),
            if (vm.status == RiderPoolStatus.error)
              AppErrorState(
                message: l10n.riderLoadError,
                retryLabel: l10n.riderRetry,
                onRetry: vm.retry,
              )
            else if (!vm.online && now != null)
              _Note(text: l10n.riderPoolOffline)
            else ...[
              if (failure != null) _Note(text: failure),
              if (vm.focusGone) _Note(text: l10n.riderPoolTaken),
              if (now != null && vm.orders.isEmpty)
                _Note(text: l10n.riderPoolEmpty)
              else if (now != null)
                for (final order in vm.orders)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: DecoratedBox(
                      // the card a push named, marked so the tap lands on the
                      // order he was told about rather than on a list
                      decoration: vm.focusOrderId == order.orderId
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                AppRadius.md,
                              ),
                              border: Border.all(
                                color: Theme.of(context).colorScheme.primary,
                                width: AppSize.focusRing,
                              ),
                            )
                          : const BoxDecoration(),
                      child: RiderPoolCard(
                        order: order,
                        now: now,
                        claiming: vm.isClaiming(order.orderId),
                        blocked: vm.atCap,
                        onClaim: () => _claim(order),
                      ),
                    ),
                  ),
            ],
            const SizedBox(height: AppSpacing.xs),
          ],
        );
      },
    );
  }
}

/// One quiet line where cards would be: offline, taken, nothing open.
class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: AppSpacing.xs,
        bottom: AppSpacing.sm,
      ),
      child: Text(
        text,
        key: ValueKey<String>('rider_pool_note_$text'),
        style: style.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
  }
}
