import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';
import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';
import 'rider_home_view_model.dart';
import 'rider_online_pill.dart';
import 'rider_presence_view_model.dart';
import 'rider_profile_screen.dart';
import 'rider_order_card.dart';
import 'rider_order_screen.dart';
import 'rider_states.dart';

/// The rider's home: the open deliveries assigned to this rider, oldest ready
/// first, with sign out. Opening one comes in the next change.
class RiderHomeScreen extends StatefulWidget {
  const RiderHomeScreen({
    required this.orders,
    required this.onSignOut,
    this.actions,
    this.onCall,
    this.services,
    super.key,
  });

  final RiderOrdersRepository orders;
  final VoidCallback onSignOut;

  /// Takes the next step on an order. Null leaves the cards unopened, which is
  /// what a build without a backend gets.
  final RiderOrderActions? actions;

  /// Dials a phone number; null hides the call buttons.
  final void Function(String phone)? onCall;

  /// The account screens (profile, online pill). Null on a build without them:
  /// the app bar then keeps its sign out button and there is no pill.
  final RiderAccountServices? services;

  @override
  State<RiderHomeScreen> createState() => _RiderHomeScreenState();
}

class _RiderHomeScreenState extends State<RiderHomeScreen>
    with WidgetsBindingObserver {
  late final RiderHomeViewModel _viewModel = RiderHomeViewModel(
    orders: widget.orders,
  );

  /// The pill's own state. It is never rebuilt from the polled snapshot, so a
  /// poll landing around a write cannot flip it back.
  late final RiderPresenceViewModel? _presence = widget.services == null
      ? null
      : RiderPresenceViewModel(
          account: widget.services!.account,
          hasUnfinished: () => _viewModel.unfinished,
          isHidden: () => _viewModel.unfinishedIsHidden,
        );

  @override
  void initState() {
    super.initState();
    _presence?.load();
    WidgetsBinding.instance.addObserver(this);
    _viewModel.start();
  }

  /// Opens one order over the bar. There is no nested Navigator in the rider
  /// tree, so `Navigator.of(context)` here is the root navigator and the bar
  /// goes with it: the back arrow means back to the list. A change made inside
  /// pops with true and the list reloads on the way back.
  Future<void> _open(RiderOrder order, RiderOrderActions actions) async {
    final changed = await Navigator.of(context).push<bool>(
      AppPageRoute<bool>(
        builder: (_) => RiderOrderScreen(
          order: order,
          actions: actions,
          onCall: widget.onCall,
        ),
      ),
    );
    if (changed ?? false) await _viewModel.refresh();
  }

  Future<void> _openAccount(RiderAccountServices services) =>
      Navigator.of(context).push<void>(
        AppPageRoute<void>(
          builder: (_) => RiderProfileScreen(
            services: services,
            orders: widget.orders,
            onSignOut: widget.onSignOut,
          ),
        ),
      );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _viewModel.refresh();
      // ops can clear the flag, so the pill is read again on resume
      _presence?.load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _viewModel.dispose();
    _presence?.dispose();
    super.dispose();
  }

  Widget _body(RiderLocalizations l10n) {
    final vm = _viewModel;
    return switch (vm.status) {
      RiderHomeStatus.notARider => RiderNotARiderState(
        onSignOut: widget.onSignOut,
      ),
      RiderHomeStatus.signedOut => RiderSignedOutState(
        onReturnToLogin: widget.onSignOut,
      ),
      RiderHomeStatus.error => AppErrorState(
        message: l10n.riderLoadError,
        retryLabel: l10n.riderRetry,
        onRetry: vm.retry,
      ),
      _ => AppSkeletonGate(
        loading: vm.status == RiderHomeStatus.loading,
        skeleton: const _Skeleton(),
        builder: (context) => vm.orders.isEmpty
            ? const RiderNoOrdersState()
            : _List(
                viewModel: vm,
                onRefresh: vm.refresh,
                actions: widget.actions,
                onOpen: _open,
              ),
      ),
    };
  }

  Widget _accountAction(RiderLocalizations l10n) {
    final services = widget.services;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: services == null
          ? AppButton(
              label: l10n.riderSignOut,
              kind: AppButtonKind.text,
              onPressed: widget.onSignOut,
            )
          : AppButton(
              label: l10n.riderAccountEntry,
              kind: AppButtonKind.text,
              leading: const Icon(Icons.person_rounded),
              onPressed: () => _openAccount(services),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final presence = _presence;
    return Scaffold(
      appBar: AppAppBar(
        title: l10n.riderHomeTitle,
        actions: [_accountAction(l10n)],
      ),
      body: Column(
        children: [
          // built from the presence read alone: a failed orders read must not
          // take the control away from a rider who can still go online
          if (presence != null)
            ListenableBuilder(
              listenable: _viewModel,
              builder: (context, _) => switch (_viewModel.status) {
                RiderHomeStatus.notARider ||
                RiderHomeStatus.signedOut => const SizedBox.shrink(),
                _ => RiderOnlineHeader(
                  viewModel: presence,
                  canCallSupport: widget.services!.canCall,
                ),
              },
            ),
          Expanded(
            child: ListenableBuilder(
              listenable: _viewModel,
              builder: (context, _) => _body(l10n),
            ),
          ),
        ],
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({
    required this.viewModel,
    required this.onRefresh,
    required this.onOpen,
    this.actions,
  });

  final RiderHomeViewModel viewModel;
  final Future<void> Function() onRefresh;
  final Future<void> Function(RiderOrder order, RiderOrderActions actions)
  onOpen;
  final RiderOrderActions? actions;

  @override
  Widget build(BuildContext context) {
    final now = viewModel.serverTime!;
    return Column(
      children: [
        // pinned above the list: a rider looking at the third card still sees it
        if (viewModel.stale) const RiderStaleBanner(),
        Expanded(
          child: AppRefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                for (final order in viewModel.orders)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: RiderOrderCard(
                      order: order,
                      now: now,
                      onTap: actions == null
                          ? null
                          : () => onOpen(order, actions!),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(AppSpacing.md),
    children: const [
      AppSkeletonLines(count: 4),
      SizedBox(height: AppSpacing.md),
      AppSkeletonLines(count: 4),
    ],
  );
}
