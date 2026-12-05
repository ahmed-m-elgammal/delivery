import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';
import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';
import '../domain/rider_statement.dart';
import 'rider_done_view.dart';
import 'rider_home_tabs.dart';
import 'rider_home_view_model.dart';
import 'rider_online_pill.dart';
import 'rider_presence_view_model.dart';
import 'rider_profile_screen.dart';
import 'rider_order_card.dart';
import 'rider_order_screen.dart';
import 'rider_skeleton.dart';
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
    this.onShopAsCustomer,
    this.statements,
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
  /// Opens the customer app. Null (a build with no side choice) hides the row,
  /// and the rider home stays the only screen a rider can reach.
  final VoidCallback? onShopAsCustomer;

  /// The rider's own money. Null on a build without the statement reader: the
  /// home then keeps the single list it had and shows no Done tab, because a
  /// tab that cannot load its figures is a tab that leads nowhere.
  final RiderStatementRepository? statements;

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

  /// 0 is the open deliveries, 1 is the money.
  int _tab = 0;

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

  /// Nothing to deliver and nothing to retry: the way out of this screen is
  /// then the only thing a rider can do on it, so it takes the primary style.
  /// With a list above it, or a retry to offer, it stays a quiet secondary.
  bool get _nothingToDo =>
      _viewModel.status != RiderHomeStatus.loading &&
      _viewModel.status != RiderHomeStatus.error &&
      _viewModel.orders.isEmpty;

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
        skeleton: const RiderSkeleton(),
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

  /// The settle line on the Done tab: only when a support number is configured
  /// and a dialler is wired, so the screen never offers a tap that does nothing.
  VoidCallback? _onCallSupport() {
    final services = widget.services;
    final dial = widget.onCall;
    final phone = services?.support.phone;
    if (services == null || dial == null || phone == null) return null;
    return () => dial(phone);
  }

  void _selectTab(int tab) {
    if (tab == _tab) return;
    AppHaptic.selection.fire();
    setState(() => _tab = tab);
  }

  /// The Orders tab: the online pill, the list and the way back to the
  /// customer app, exactly as the home was before the Done tab existed.
  Widget _now(RiderLocalizations l10n) {
    final presence = _presence;
    return Column(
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
          // the way back to the customer side: outside the list and below it, so
          // it is on screen in the empty and error states too and a rider scrolled
          // into a long list never has to hunt for the only exit from this screen
          if (widget.onShopAsCustomer != null)
            ListenableBuilder(
              listenable: _viewModel,
              builder: (context, _) => switch (_viewModel.status) {
                RiderHomeStatus.notARider ||
                RiderHomeStatus.signedOut => const SizedBox.shrink(),
                _ => _ShopAsCustomerRow(
                  onTap: widget.onShopAsCustomer!,
                  primary: _nothingToDo,
                ),
              },
            ),
        ],
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final statements = widget.statements;
    return Scaffold(
      appBar: AppAppBar(
        title: l10n.riderHomeTitle,
        actions: [_accountAction(l10n)],
      ),
      body: statements == null
          ? _now(l10n)
          : RiderHomeTabs(
              index: _tab,
              onSelected: _selectTab,
              now: _now(l10n),
              done: RiderDoneView(
                statements: statements,
                onCallSupport: _onCallSupport(),
              ),
            ),
    );
  }
}

/// The rider's way back into the customer app. Secondary while there are
/// deliveries to work; primary when there is nothing else on the screen, so the
/// rider with no deliveries at all gets the loudest version of the one thing
/// they can do.
class _ShopAsCustomerRow extends StatelessWidget {
  const _ShopAsCustomerRow({required this.onTap, required this.primary});

  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: AppButton(
        label: l10n.riderShopAsCustomer,
        kind: primary ? AppButtonKind.primary : AppButtonKind.secondary,
        onPressed: onTap,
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
