import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:promo/promo.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/cart_localizations.dart';
import '../domain/address_autofill.dart';
import '../domain/checkout_policy.dart';
import 'address_route.dart';
import 'cart_view_model.dart';
import 'checkout_steps.dart';
import 'profile_gate_screen.dart';
import 'widgets/cart_empty_state.dart';
import 'widgets/cart_store_write_notice.dart';
import 'widgets/cart_placed_state.dart';
import 'widgets/checkout_address_step.dart';
import 'widgets/checkout_bar.dart';
import 'widgets/checkout_cart_step.dart';
import 'widgets/checkout_payment_step.dart';
import 'widgets/checkout_steps_frame.dart';

/// sticky Place order button carrying the server's total. A layout only: every
/// number, decision and refusal comes from [CartViewModel] (AGENTS.md rule 1).
class CartScreen extends StatefulWidget {
  const CartScreen({
    required this.cartRepository,
    required this.promoRepository,
    required this.ordersRepository,
    this.catalog,
    this.quoteSource,
    this.scheduleSource,
    this.orderPlacement,
    this.addressBook,
    this.locationService,
    this.autofill,
    this.initialPromoCode,
    required this.addressLine,
    required this.etaLine,
    this.viewModel,
    this.onAddMoreItems,
    this.onBrowseVendors,
    this.onTrackOrder,
    this.policy = CheckoutPolicy.unknown,
    super.key,
  });

  /// The shared cart seam instance from the composition root.
  final CartRepository cartRepository;

  /// The promo validation seam from the composition root.
  final PromoRepository promoRepository;

  /// The orders seam placement writes through.
  final OrdersRepository ordersRepository;

  /// The live menu re-read on open; null without a backend.
  final CatalogRepository? catalog;

  /// Who prices the order (0079, 0167); null on a build without one, which then
  /// cannot price an order and cannot place one either.
  final CartQuoteSource? quoteSource;

  /// Who answers the times a scheduled order can be for (0354).
  final ScheduleSlotSource? scheduleSource;

  /// How an address is saved, when the customer has none.
  final OrderPlacement? orderPlacement;

  /// The customer's saved addresses.
  final AddressBook? addressBook;

  /// Where the device is, for the address screen.
  final LocationService? locationService;

  /// The address autofill; null on a build with the switch off.
  final AddressAutofill? autofill;

  /// A code the customer picked on a home promo (tasks 5.3).
  final String? initialPromoCode;

  /// Already-localized fixture address lines (location module later).
  final String addressLine;

  /// The area under the address, already localized.
  final String? etaLine;

  /// Test hook; null creates the real view model.
  final CartViewModel? viewModel;

  /// "Add more items" returns to where the user came from; null pops.
  final VoidCallback? onAddMoreItems;

  /// Empty-state action; null pops.
  final VoidCallback? onBrowseVendors;

  /// Success-state action: open order tracking; null pops back home.
  final VoidCallback? onTrackOrder;

  /// The backend's checkout policy. Nothing in the cart reads it now: the
  /// free-cancel promise is the shop's answer, not a number of minutes (0363).
  final CheckoutPolicy policy;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late final CartViewModel _viewModel;
  late final TextEditingController _noteController;
  late final TextEditingController _promoController;

  /// Which step is in hand: navigation, not part of what the order is, and
  /// deliberately not saved, so a relaunch lands on step 1 with everything
  /// intact. On the screen because the view model is at the line cap.
  late final CheckoutSteps _steps;

  /// The steps reached so far: a step is built on first visit and stays in the
  /// tree, so it keeps its scroll position and an unseen step announces nothing.
  final Set<int> _visited = {0};

  bool _ownsViewModel = false;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        CartViewModel(
          cartRepository: widget.cartRepository,
          promoRepository: widget.promoRepository,
          ordersRepository: widget.ordersRepository,
          catalog: widget.catalog,
          quoteSource: widget.quoteSource,
          scheduleSource: widget.scheduleSource,
          addressBook: widget.addressBook,
        );
    _noteController = TextEditingController(text: _viewModel.note)
      ..addListener(() => _viewModel.setNote(_noteController.text));
    final initialCode = widget.initialPromoCode;
    _promoController = TextEditingController(text: initialCode);
    if (initialCode != null) _viewModel.applyPromo(initialCode);
    _steps = CheckoutSteps(
      cartValid: () => !_viewModel.isEmpty,
      addressValid: () =>
          (_viewModel.pickup && _viewModel.pickupAvailable) ||
          _viewModel.selectedAddress != null ||
          // the server falls back to the customer's default address, which is
          // what happened before this screen had steps: a read that failed, or
          // a build with no address book, cannot be a wall with no door
          !_viewModel.canPickAddress ||
          _viewModel.addressesFailed,
      paymentValid: () =>
          _viewModel.summary.totalPiasters != null &&
          !_viewModel.quoteFailed &&
          !_viewModel.placing,
    );
    // the cart emptied under the flow: there is nothing to be on but step 1
    _viewModel.addListener(_clampStepsToCart);
    // the menu may have moved since the items went in: check before the
    // customer is allowed to place the order
    _viewModel.refreshParts();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_clampStepsToCart);
    _steps.dispose();
    _noteController.dispose();
    _promoController.dispose();
    // dispose only self-created view models, never injected ones
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  /// The complete-profile gate: it asks only for what is missing.
  Future<void> _openProfileGate() async {
    final placement = widget.orderPlacement;
    final service = widget.locationService;
    if (placement == null || service == null) return;
    final done = await Navigator.of(context).push<bool>(
      AppPageRoute<bool>(
        builder: (_) =>
            ProfileGateScreen(placement: placement, locationService: service),
      ),
    );
    if (done == true) await _viewModel.placeOrder();
  }

  /// The payment bar's path: the order needed an address to be placed, so
  /// saving one places the order the customer already asked for.
  Future<void> _addAddress() async {
    final saved = await openAddressScreen(
      context,
      placement: widget.orderPlacement,
      locationService: widget.locationService,
      autofill: widget.autofill,
      addressBook: widget.addressBook,
    );
    if (saved != null) await _viewModel.placeOrder();
  }

  /// The address step's path: the saved address becomes this order's, and the
  /// customer carries on. It must never place the order - the confirm is step
  /// 3, and one sent from step 2 goes to whatever address the server falls
  /// back to.
  Future<void> _addAddressForStep() async {
    final saved = await openAddressScreen(
      context,
      placement: widget.orderPlacement,
      locationService: widget.locationService,
      autofill: widget.autofill,
      addressBook: widget.addressBook,
    );
    if (saved != null) _viewModel.addressSaved(saved);
  }

  /// The cart emptied while the customer was further in: back to step 1, with
  /// nothing reached beyond it.
  void _clampStepsToCart() {
    if (_viewModel.isEmpty) _steps.clampToCart();
  }

  /// One step in its own scroll view, so each keeps its own scroll position.
  Widget _stepBody(Widget child) =>
      ListView(padding: const EdgeInsets.all(AppSpacing.md), children: [child]);

  /// The body of one step; the state behind all three is one object.
  Widget _stepFor(int index) => switch (index) {
    1 => CheckoutAddressStep(
      viewModel: _viewModel,
      onAddAddress: _addAddressForStep,
      canAddNew:
          widget.orderPlacement != null && widget.locationService != null,
      areaLine: widget.etaLine,
    ),
    2 => CheckoutPaymentStep(
      viewModel: _viewModel,
      promoController: _promoController,
      onEditAddress: () => _steps.goTo(CheckoutStep.address),
    ),
    _ => CheckoutCartStep(
      viewModel: _viewModel,
      noteController: _noteController,
      onAddMoreItems: widget.onAddMoreItems,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final animation = Listenable.merge([_viewModel, _steps]);
    // the arrow, the gesture and the strip all follow the step, so the whole
    // scaffold listens to it
    return ListenableBuilder(
      listenable: _steps,
      builder: (context, _) {
        // recorded here, not in build: the step changes rebuild this builder,
        // not the screen around it
        _visited.add(_steps.index);
        return PopScope(
          // back leaves the checkout on step 1 and goes back a step after it;
          // while place_order is on the wire it does nothing, because the order
          // may already exist on the server.
          canPop: _steps.index == 0 && !_viewModel.placing,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || _viewModel.placing) return;
            _steps.back();
          },
          child: Scaffold(
            appBar: AppAppBar(
              title: l10n.checkoutTitle,
              leading: _steps.index == 0
                  ? null
                  : BackButton(
                      onPressed: _viewModel.placing ? null : _steps.back,
                    ),
            ),
            body: AnimatedBuilder(
              animation: animation,
              builder: (context, _) {
                final placed = _viewModel.placedOrder;
                if (placed != null) {
                  return CartPlacedState(
                    displayId: placed.displayId,
                    totalPiasters: placed.totalPiasters,
                    quotedTotalPiasters: _viewModel.placedQuotedTotalPiasters,
                    onTrack:
                        widget.onTrackOrder ??
                        () => Navigator.of(context).maybePop(),
                  );
                }
                if (_viewModel.isEmpty) {
                  return CartEmptyState(
                    storeWriteFailed: _viewModel.storeWriteFailed,
                    refreshing: _viewModel.refreshing,
                    onRetryStoreWrite: _viewModel.retryStoreWrite,
                    onBrowseVendors:
                        widget.onBrowseVendors ??
                        () => Navigator.of(context).maybePop(),
                  );
                }
                return AppContentWidth(
                  child: CheckoutStepsFrame(
                    labels: [l10n.stepCart, l10n.stepAddress, l10n.stepPayment],
                    active: _steps.index,
                    reachable: _steps.reachable,
                    onStepTap: (index) =>
                        _steps.goTo(CheckoutStep.values[index]),
                    notice: _viewModel.storeWriteFailed
                        ? CartStoreWriteNotice(
                            onRetry: _viewModel.retryStoreWrite,
                          )
                        : null,
                    child: IndexedStack(
                      index: _steps.index,
                      children: [
                        for (var i = 0; i < CheckoutStep.values.length; i++)
                          if (_visited.contains(i))
                            _stepBody(_stepFor(i))
                          else
                            const SizedBox.shrink(),
                      ],
                    ),
                  ),
                );
              },
            ),
            bottomNavigationBar: AnimatedBuilder(
              animation: animation,
              builder: (context, _) => CheckoutStepsBar(
                viewModel: _viewModel,
                steps: _steps,
                canFixProfile:
                    widget.orderPlacement != null &&
                    widget.locationService != null,
                onAddAddress: _addAddress,
                onOpenProfileGate: _openProfileGate,
              ),
            ),
          ),
        );
      },
    );
  }
}
