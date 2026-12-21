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
import 'widgets/cancel_window_note.dart';
import 'widgets/cart_placed_state.dart';
import 'widgets/checkout_bar.dart';
import 'widgets/checkout_help_row.dart';
import 'widgets/deliver_to_card.dart';
import 'widgets/fulfilment_choice.dart';
import 'widgets/order_summary_card.dart';
import 'widgets/order_summary_sheet.dart';
import 'widgets/payment_method_section.dart';
import 'widgets/pickup_point_card.dart';
import 'widgets/promo_code_card.dart';
import 'widgets/special_request_row.dart';
import 'widgets/special_request_sheet.dart';

/// sticky Place order button carrying the server's total. A layout only: every
/// number, decision and refusal comes from [CartViewModel] (AGENTS.md rule 1).
class CartScreen extends StatefulWidget {
  const CartScreen({
    required this.cartRepository,
    required this.promoRepository,
    required this.ordersRepository,
    this.catalog,
    this.quoteSource,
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
    this.balancePlacement,
    this.readBalance,
    super.key,
  });

  /// The shared cart seam instance from the composition root.
  final CartRepository cartRepository;

  /// Paying from the customer's balance (0286). Null on a build that cannot:
  /// the checkout then offers cash alone, which is what it offered before.
  final BalanceOrderPlacement? balancePlacement;

  /// Reads what his balance holds, so the checkout can offer it when it covers
  /// the order. Null draws no balance row at all.
  final Future<int?> Function()? readBalance;

  /// The promo validation seam from the composition root.
  final PromoRepository promoRepository;

  /// The orders seam placement writes through.
  final OrdersRepository ordersRepository;

  /// The live menu re-read on open; null without a backend.
  final CatalogRepository? catalog;

  /// Who prices the order (0079, 0167); null on a build without one, which then
  /// cannot price an order and cannot place one either.
  final CartQuoteSource? quoteSource;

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

  /// The backend's checkout policy (the free-cancel window).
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
          addressBook: widget.addressBook,
          policy: widget.policy,
          balance: widget.balancePlacement,
          readBalance: widget.readBalance,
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
            return AppEmptyState(
              icon: Icons.shopping_cart_outlined,
              primaryAction: true,
              title: l10n.emptyCartTitle,
              message: l10n.emptyCartMessage,
              actionLabel: l10n.browseVendors,
              onAction:
                  widget.onBrowseVendors ??
                  () => Navigator.of(context).maybePop(),
            );
          }
          final pickup = _viewModel.pickup;
          final vendor = _viewModel.parts.first.vendor;
          final summary = _viewModel.summary;
          final help = vendorHelpActions(
            parts: _viewModel.parts,
            open: widget.onOpenLink,
            message: l10n.supportWhatsAppMessage,
          );
          return AppContentWidth(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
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
                const SizedBox(height: AppSpacing.md),
                // a pickup order is collected from the branch, so the address
                // card and the delivery fee are not part of it (0045)
                if (pickup)
                  PickupPointCard(
                    branchName: vendor.branchName ?? '',
                    branchAddress: vendor.branchAddress ?? '',
                  )
                else
                  DeliverToCard(
                    addressLine:
                        _viewModel.selectedAddress?.line ?? widget.addressLine,
                    addressLabel: _viewModel.selectedAddress?.label,
                    etaLine: widget.etaLine,
                    onChange: _viewModel.canPickAddress ? _changeAddress : null,
                  ),
                const SizedBox(height: AppSpacing.md),
                OrderSummaryCard(
                  itemCount: summary.itemCount,
                  itemsTotalPiasters: summary.itemsTotalPiasters,
                  deliveryPiasters: summary.deliveryPiasters,
                  discountPiasters: _viewModel.summary.discountPiasters,
                  totalPiasters: summary.totalPiasters,
                  showDelivery: !pickup,
                  pricing: _viewModel.quoteReading,
                  pricingFailed: _viewModel.quoteFailed,
                  onShowLines: () => openOrderSummary(
                    context,
                    viewModel: _viewModel,
                    onAddMore:
                        widget.onAddMoreItems ??
                        () => Navigator.of(context).maybePop(),
                  ),
                  onRetry: _viewModel.retryQuote,
                ),
                const SizedBox(height: AppSpacing.md),
                PromoCodeCard(
                  controller: _promoController,
                  applying: _viewModel.promoApplying,
                  invalid: _viewModel.promoInvalid,
                  appliedCode: _viewModel.appliedPromo?.code,
                  appliedDescription: _viewModel.appliedPromo == null
                      ? null
                      : l10n.promoDiscountLine(
                          AppNumberFormat.egpFromPiasters(
                            _viewModel.appliedPromo!.discountTotalPiasters,
                            lang,
                          ),
                        ),
                  canApply: summary.deliveryPiasters != null,
                  onApply: () => _viewModel.applyPromo(_promoController.text),
                  onRemove: () {
                    _viewModel.removePromo();
                    _promoController.clear();
                  },
                  onTextChanged: _viewModel.promoTextChanged,
                ),
                const SizedBox(height: AppSpacing.md),
                SpecialRequestRow(
                  note: _viewModel.note,
                  onOpen: () async {
                    final note = await openSpecialRequest(
                      context,
                      note: _viewModel.note,
                    );
                    if (note != null) _noteController.text = note;
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                PaymentMethodSection(
                  pickup: pickup,
                  balancePiasters: _viewModel.balancePiasters,
                  useBalance: _viewModel.useBalance,
                  balanceCovers: _viewModel.balanceCoversTotal,
                  onUseBalance: _viewModel.setUseBalance,
                ),
                if (summary.cancelWindowMinutes != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  CancelWindowNote(windowMinutes: summary.cancelWindowMinutes!),
                ],
                const SizedBox(height: AppSpacing.md),
                CheckoutHelpRow(onCall: help.call, onWhatsApp: help.whatsApp),
                const SizedBox(height: AppSpacing.lg),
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
