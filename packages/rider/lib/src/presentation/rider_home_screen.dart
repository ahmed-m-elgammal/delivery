import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';
import '../domain/rider_order.dart';
import '../domain/rider_order_links.dart';
import '../domain/rider_order_actions.dart';
import '../domain/rider_pool.dart';
import '../domain/rider_history.dart';
import '../domain/rider_statement.dart';
import 'rider_done_view.dart';
import 'rider_history_view.dart';
import 'rider_home_list.dart';
import 'rider_home_tabs.dart';
import 'rider_home_view_model.dart';
import 'rider_location_reporter.dart';
import 'rider_presence_bar.dart';
import 'rider_presence_view_model.dart';
import 'rider_profile_screen.dart';
import 'rider_order_screen.dart';
import 'rider_push_focus.dart';
import 'rider_skeleton.dart';
import 'rider_pool_section.dart';
import 'rider_shop_as_customer_row.dart';
import 'rider_states.dart';

/// The rider's home: this rider's open deliveries, oldest ready first.
class RiderHomeScreen extends StatefulWidget {
  const RiderHomeScreen({
    required this.orders,
    required this.onSignOut,
    this.actions,
    this.links,
    this.services,
    this.onShopAsCustomer,
    this.statements,
    this.history,
    this.statementFreshFor = AppDuration.moneyFresh,
    this.pool,
    this.pushPart,
    this.location,
    super.key,
  });

  final RiderOrdersRepository orders;
  final VoidCallback onSignOut;

  /// Takes the next step on an order; null leaves the cards unopened.
  final RiderOrderActions? actions;

  /// What the order screen can open: the dialler, the maps app. Null hides both.
  final RiderOrderLinks? links;

  /// The account screens (profile, online pill). Null on a build without them:
  /// the app bar then keeps its sign out button and there is no pill.
  final RiderAccountServices? services;

  /// Opens the customer app. Null (a build with no side choice) hides the row,
  /// and the rider home stays the only screen a rider can reach.
  final VoidCallback? onShopAsCustomer;

  /// The rider's own money. Null on a build without the statement reader: the
  /// home keeps its single list and shows no Done tab that leads nowhere.
  final RiderStatementRepository? statements;

  /// Cache window passed to the money view; not used for a forced reload.
  final Duration statementFreshFor;

  /// The rider's finished deliveries. Null: the home shows two tabs, not three.
  final RiderHistoryRepository? history;

  /// The open pool a rider claims from (0109). Null: assigned deliveries only.
  final RiderPoolRepository? pool;

  /// The bag a tapped push named, opened once the list has it (0133, 0149).
  final ValueNotifier<String?>? pushPart;

  /// Sends the rider's position while they are online (0176). Null on a build
  /// without a device or a backend: nothing reports, and the pool keeps sorting
  /// by ready time with no distance on the cards.
  final RiderLocationReporter? location;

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

  /// 0 is the open deliveries, 1 is the money, 2 is the history.
  int _tab = 0;

  /// Bumped when the money tab becomes visible or the app resumes: the Done tab
  /// re-reads the statement instead of showing the balance from before the last
  /// delivery (the view model reuses a read inside its freshness window).
  int _doneToken = 0;

  /// Bumped when something actually moved the money (a delivery finished), so
  /// the statement is re-read whatever its age.
  int _doneReload = 0;

  /// Bumped when the history tab becomes visible: a delivery finished since the
  /// last look belongs at the top of that list, not only in the money tab.
  int _historyToken = 0;

  @override
  void initState() {
    super.initState();
    _presence?.load();
    _presence?.addListener(_followPresence);
    WidgetsBinding.instance.addObserver(this);
    _viewModel.start();
    widget.location?.start();
  }

  /// The pill went online, so the position loop starts with it. The other
  /// direction needs no listener: the reporter stops on the server's own
  /// "offline" answer, which is the authority the pill reads too.
  void _followPresence() {
    if (_presence?.online == true) widget.location?.start();
  }

  /// Opens one order over the bar; a change inside pops with true, so the list
  /// reloads.
  Future<void> _open(RiderOrder order, RiderOrderActions actions) async {
    final changed = await Navigator.of(context).push<bool>(
      AppPageRoute<bool>(
        builder: (_) => RiderOrderScreen(
          order: order,
          actions: actions,
          onCall: widget.links?.call,
          onOpenMaps: widget.links?.open,
          onHelp: widget.links?.help(
            RiderLocalizations.of(context).riderOrderNumber(order.number),
            widget.services?.support,
          ),
        ),
      ),
    );
    if (changed ?? false) {
      await _viewModel.refresh();
      // a finished delivery is the one thing that moves the balance while the
      // rider is on the other tab
      if (mounted) setState(() => _doneReload++);
    }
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
      // ops can clear the flag, so the pill is read again on resume
      _presence?.load();
      // and the position loop comes back with the app, if it was reporting
      widget.location?.resume();
      // the poll restarts on whichever tab is showing, so a delivery assigned
      // while the app was away is not hidden behind the money screen
      _viewModel.resume();
      if (_tab == 1) {
        // the money screen does not poll: read it once, now
        setState(() => _doneToken++);
      }
      if (_tab == 2) setState(() => _historyToken++);
    } else {
      // backgrounded or covered: nothing to poll for, and nothing to send.
      // The GPS stops here, which is the whole battery answer (0176): a rider
      // who is not looking at the app costs nothing.
      _viewModel.pause();
      widget.location?.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _viewModel.dispose();
    _presence?.removeListener(_followPresence);
    widget.location?.stop();
    _presence?.dispose();
    super.dispose();
  }

  /// Nothing to deliver and nothing to retry: the way out is then the only
  /// thing to do, so it takes the primary style; otherwise it stays quiet.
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
        builder: (context) => vm.orders.isEmpty && widget.pool == null
            ? const RiderNoOrdersState()
            : RiderHomeList(
                viewModel: vm,
                onRefresh: vm.refresh,
                actions: widget.actions,
                onOpen: _open,
                header: widget.pool == null
                    ? null
                    : RiderPoolSection(
                        pool: widget.pool!,
                        onClaimed: vm.refresh,
                      ),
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

  void _selectTab(int tab) {
    if (tab == _tab) return;
    AppHaptic.selection.fire();
    setState(() {
      _tab = tab;
      if (tab == 2) {
        _historyToken++;
        // the live poll keeps running: a rider reading his history still has to
        // see a delivery the moment it is assigned
      } else if (tab == 1) {
        // the statement is read on entry (reused if it is still fresh). The
        // order poll keeps running: riders see every live order and take any
        // of them, so a rider parked on his money still has to see a delivery
        // the moment it is assigned. This tab is not a place the poll stops.
        _doneToken++;
      } else {
        // back on the list: read once now rather than wait for the next tick
        _viewModel.resume();
      }
    });
  }

  /// The Orders tab: the list and the way back to the customer app, exactly as
  /// the home was before the Done tab existed.
  Widget _now(RiderLocalizations l10n) {
    return Column(
      children: [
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
              _ => RiderShopAsCustomerRow(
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
    // The bar names the section the body is showing: "Orders" over a ledger of
    // money said nothing above the fold was about money.
    final history = widget.history;
    final title = switch (_tab) {
      1 when statements != null => l10n.riderDoneTitle,
      2 when history != null => l10n.riderHistoryTitle,
      _ => l10n.riderHomeTitle,
    };
    return RiderPushFocus(
      partId: widget.pushPart,
      orderFor: _viewModel.cardFor,
      onOpen: (order) => _open(order, widget.actions!),
      child: Scaffold(
        appBar: AppAppBar(title: title, actions: [_accountAction(l10n)]),
        body: Column(
          children: [
            RiderPresenceBar(
              viewModel: _viewModel,
              presence: _presence,
              canCallSupport: widget.services?.canCall ?? false,
            ),
            Expanded(
              child: statements == null
                  ? _now(l10n)
                  : RiderHomeTabs(
                      index: _tab,
                      onSelected: _selectTab,
                      now: _now(l10n),
                      money: RiderDoneView(
                        statements: statements,
                        services: widget.services,
                        refreshToken: _doneToken,
                        reloadToken: _doneReload,
                        freshFor: widget.statementFreshFor,
                      ),
                      history: history == null
                          ? null
                          : RiderHistoryView(
                              history: history,
                              refreshToken: _historyToken,
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
