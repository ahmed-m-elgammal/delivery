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
import 'address_picker.dart';
import 'address_route.dart';
import 'cart_view_model.dart';
import 'profile_gate_screen.dart';
import 'widgets/cart_delivery_section.dart';
import 'widgets/cart_order_section.dart';
import 'widgets/cart_payment_section.dart';
import 'widgets/cart_store_write_notice.dart';
import 'widgets/cart_placed_state.dart';
import 'widgets/cart_schedule_section.dart';
import 'widgets/checkout_bar.dart';
import 'widgets/clear_cart_button.dart';
import 'widgets/fulfilment_choice.dart';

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
    this.onOpenLink,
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

  /// The app's one link launcher, for the shop's Call and WhatsApp.
  final void Function(Uri link)? onOpenLink;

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
    // the menu may have moved since the items went in: check before the
    // customer is allowed to place the order
    _viewModel.refreshParts();
  }

  @override
  void dispose() {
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

  /// Which address this order goes to.
  Future<void> _changeAddress() async {
    final answer = await showAddressPickerSheet(
      context,
      addresses: _viewModel.addresses,
      selectedId: _viewModel.selectedAddress?.id,
    );
    if (!mounted || answer == null) return;
    if (answer == addNewAddressAnswer) {
      final saved = await openAddressScreen(
        context,
        placement: widget.orderPlacement,
        locationService: widget.locationService,
        autofill: widget.autofill,
        addressBook: widget.addressBook,
      );
      if (saved != null) _viewModel.addressSaved(saved);
      return;
    }
    _viewModel.selectAddress(answer);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppAppBar(title: l10n.checkoutTitle),
      body: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) {
          final placed = _viewModel.placedOrder;
          if (placed != null) {
            return CartPlacedState(
              displayId: placed.displayId,
              totalPiasters: placed.totalPiasters,
              quotedTotalPiasters: _viewModel.placedQuotedTotalPiasters,
              onTrack:
                  widget.onTrackOrder ?? () => Navigator.of(context).maybePop(),
            );
          }
          if (_viewModel.isEmpty) {
            if (_viewModel.refreshing) return const Center(child: AppSpinner());
            return Column(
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
                Expanded(
                  child: AppEmptyState(
                    icon: Icons.shopping_cart_outlined,
                    primaryAction: true,
                    title: l10n.emptyCartTitle,
                    message: l10n.emptyCartMessage,
                    actionLabel: l10n.browseVendors,
                    onAction:
                        widget.onBrowseVendors ??
                        () => Navigator.of(context).maybePop(),
                  ),
                ),
              ],
            );
          }
          final pickup = _viewModel.pickup;
          return AppContentWidth(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (_viewModel.storeWriteFailed)
                  CartStoreWriteNotice(
                    onRetry: _viewModel.retryStoreWrite,
                  ),
                ClearCartButton(
                  itemCount: _viewModel.summary.itemCount,
                  onClear: _viewModel.clearCart,
                  enabled: !_viewModel.placing,
                ),
                FulfilmentChoice(
                  value: _viewModel.fulfilment,
                  pickupAvailable: _viewModel.pickupAvailable,
                  pickupBlockedLine: _viewModel.pickupAvailable
                      ? null
                      : _viewModel.parts.length > 1
                      ? l10n.pickupBlockedOneVendor
                      : l10n.pickupBlockedNoBranch,
                  onChanged: _viewModel.setFulfilment,
                ),
                CartScheduleSection(
                  schedule: _viewModel.schedule,
                  onOpen: _viewModel.loadScheduleSlots,
                ),
                const SizedBox(height: AppSpacing.md),
                CartDeliverySection(
                  viewModel: _viewModel,
                  addressLine: widget.addressLine,
                  etaLine: widget.etaLine,
                  scheduledFor: _viewModel.scheduledFor,
                  onChange: _changeAddress,
                ),
                const SizedBox(height: AppSpacing.md),
                CartOrderSection(
                  viewModel: _viewModel,
                  promoController: _promoController,
                  noteController: _noteController,
                  lang: lang,
                  onAddMoreItems: widget.onAddMoreItems,
                ),
                CartPaymentSection(pickup: pickup),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: CheckoutBottomBar(
        viewModel: _viewModel,
        canFixProfile:
            widget.orderPlacement != null && widget.locationService != null,
        onPlaceOrder: _viewModel.placeOrder,
        onAddAddress: _addAddress,
        onOpenProfileGate: _openProfileGate,
      ),
    );
  }
}
