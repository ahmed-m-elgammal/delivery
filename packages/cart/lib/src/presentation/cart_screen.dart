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


  /// The backend's checkout policy, read at start. Nothing in the cart reads it
  /// now: the free-cancel promise is the shop's answer, not a number of minutes
  /// (0363). It stays on the constructor because the app still hands it over,
  /// and goes when the startup read that fills it goes.
  final CheckoutPolicy policy;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late final CartViewModel _viewModel;
  late final TextEditingController _noteController;
  late final TextEditingController _promoController;

  /// Which of the three steps is in hand. It lives on the screen rather than on
  /// the view model because the view model is at the repo's line cap
  /// (AGENTS.md rule 4) and because a step is navigation: it is not part of
  /// what the order is, and it is deliberately not saved, so a relaunch lands
  /// on step 1 with everything intact.
  late final CheckoutSteps _steps;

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
          _viewModel.selectedAddress != null,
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

  /// The cart emptied while the customer was further in: back to step 1, with
  /// nothing reached beyond it.
  void _clampStepsToCart() {
    if (_viewModel.isEmpty) _steps.clampToCart();
  }

  /// One step's body in its own scroll view. The three live in an IndexedStack,
  /// so each keeps its scroll position while the customer moves between them in
  /// one visit and starts at the top the first time it is opened.
  Widget _stepBody(Widget child) => ListView(
    padding: const EdgeInsets.all(AppSpacing.md),
    children: [child],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final animation = Listenable.merge([_viewModel, _steps]);
    return PopScope(
      // on the first step the back gesture leaves the checkout, as it always
      // has; further in it goes back one step. While place_order is on the wire
      // it does nothing: the order may already exist on the server.
      canPop: _steps.index == 0 && !_viewModel.placing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _viewModel.placing) return;
        _steps.back();
      },
      child: Scaffold(
        appBar: AppAppBar(
          title: l10n.checkoutTitle,
          // the bar's own arrow is the same choice as the gesture: pop on step
          // 1, back a step after it
          leading: _steps.index == 0
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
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
              child: Column(
                children: [
                  if (_viewModel.storeWriteFailed)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: CartStoreWriteNotice(
                        onRetry: _viewModel.retryStoreWrite,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                      0,
                    ),
                    child: AppStepTracker(
                      steps: [
                        l10n.stepCart,
                        l10n.stepAddress,
                        l10n.stepPayment,
                      ],
                      done: _steps.index,
                      active: _steps.index,
                      reachable: _steps.reachable,
                      onStepTap: (index) =>
                          _steps.goTo(CheckoutStep.values[index]),
                    ),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _steps.index,
                      children: [
                        _stepBody(
                          CheckoutCartStep(
                            viewModel: _viewModel,
                            noteController: _noteController,
                            onAddMoreItems: widget.onAddMoreItems,
                          ),
                        ),
                        _stepBody(
                          CheckoutAddressStep(
                            viewModel: _viewModel,
                            onAddAddress: _addAddress,
                            canAddNew:
                                widget.orderPlacement != null &&
                                widget.locationService != null,
                          ),
                        ),
                        _stepBody(
                          CheckoutPaymentStep(
                            viewModel: _viewModel,
                            promoController: _promoController,
                            onEditAddress: () =>
                                _steps.goTo(CheckoutStep.address),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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
                widget.orderPlacement != null && widget.locationService != null,
            onAddAddress: _addAddress,
            onOpenProfileGate: _openProfileGate,
          ),
        ),
      ),
    );
  }
}
