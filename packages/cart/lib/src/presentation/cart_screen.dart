import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:promo/promo.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/cart_localizations.dart';
import '../domain/checkout_policy.dart';
import 'address_picker.dart';
import 'address_screen.dart';
import 'cart_view_model.dart';
import 'profile_gate_screen.dart';
import 'widgets/cancel_window_note.dart';
import 'widgets/cart_placed_state.dart';
import 'widgets/checkout_actions.dart';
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

/// Checkout (Ali's reference, 17 Dec; wireframe 3-checkout before it): the
/// order summary with its line items behind a tap, the promo row, the special
/// request row, the one payment method, the free-cancel window the backend
/// actually keeps, and one sticky Place order button carrying the server's
/// total. Guests never reach this screen (Ali 52467270).
///
/// The screen is a layout: every number, decision and refusal comes from
/// [CartViewModel] (AGENTS.md rule 1).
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

  /// How an address is saved, when the customer has none.
  final OrderPlacement? orderPlacement;

  /// The customer's saved addresses.
  final AddressBook? addressBook;

  /// Where the device is, for the address screen.
  final LocationService? locationService;

  /// A code the customer picked on a home promo (tasks 5.3).
  final String? initialPromoCode;

  /// Already-localized fixture address lines (location module later).
  final String addressLine;

  /// The area under the address, already localized; null draws no line.
  final String? etaLine;

  /// Test hook; null creates the real view model.
  final CartViewModel? viewModel;

  /// "Add more items" returns to where the user came from; null pops.
  final VoidCallback? onAddMoreItems;

  /// Empty-state action; null pops.
  final VoidCallback? onBrowseVendors;

  /// Success-state action: open order tracking; null pops back home.
  final VoidCallback? onTrackOrder;

  /// The app's one external-link launcher, for the shop's Call and WhatsApp;
  /// null draws no help row.
  final void Function(Uri link)? onOpenLink;

  /// The backend's checkout policy (the free-cancel window), read once at
  /// start. Unknown draws no promise.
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

  /// The complete-profile gate: it asks only for what is missing and returns
  /// when nothing is, so checkout retries the placement with the order ready.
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

  /// The customer has no address: save one, then place the order again.
  Future<void> _addAddress() async {
    final placement = widget.orderPlacement;
    final service = widget.locationService;
    if (placement == null || service == null) return;
    final saved = await Navigator.of(context).push<CustomerAddress>(
      AppPageRoute<CustomerAddress>(
        builder: (_) =>
            AddressScreen(placement: placement, locationService: service),
      ),
    );
    if (saved != null) await _viewModel.placeOrder();
  }

  /// Which address this order goes to: the sheet lists the saved ones and
  /// offers the address screen for a new one.
  Future<void> _changeAddress() async {
    final answer = await showAddressPickerSheet(
      context,
      addresses: _viewModel.addresses,
      selectedId: _viewModel.selectedAddress?.id,
    );
    if (!mounted || answer == null) return;
    if (answer == addNewAddressAnswer) {
      await _addNewAddress();
      return;
    }
    _viewModel.selectAddress(answer);
  }

  /// A new address saved from checkout becomes the one this order goes to.
  Future<void> _addNewAddress() async {
    final placement = widget.orderPlacement;
    final service = widget.locationService;
    if (placement == null || service == null) return;
    final saved = await Navigator.of(context).push<CustomerAddress>(
      AppPageRoute<CustomerAddress>(
        builder: (_) =>
            AddressScreen(placement: placement, locationService: service),
      ),
    );
    if (saved != null) _viewModel.addressSaved(saved);
  }

  /// The line items, with the stepper that changes them.
  Future<void> _openLines() async {
    final lang = Localizations.localeOf(context).languageCode;
    await showOrderSummarySheet(
      context,
      lines: _viewModel.summary.linesFor(lang),
      totalPiasters: _viewModel.summary.totalPiasters,
      onQuantity: _viewModel.setQuantity,
      onAddMore:
          widget.onAddMoreItems ?? () => Navigator.of(context).maybePop(),
    );
  }

  /// The special request: a sheet with the note field, saved onto the order.
  Future<void> _openNote() async {
    final note = await showSpecialRequestSheet(
      context,
      note: _viewModel.note,
    );
    if (note == null) return;
    _noteController.text = note;
  }

  /// The shop's own numbers, from its branch: the only people who can change
  /// what is in the bag. A multi-vendor cart has no single shop to call.
  ({VoidCallback? call, VoidCallback? whatsApp}) _helpActions(
    CartLocalizations l10n,
  ) {
    final open = widget.onOpenLink;
    final parts = _viewModel.parts;
    if (open == null || parts.length != 1) {
      return (call: null, whatsApp: null);
    }
    final phones = parts.first.vendor.branchPhones;
    if (phones.isEmpty) return (call: null, whatsApp: null);
    final phone = phones.first;
    final call = telUri(phone);
    final whatsApp = whatsAppUri(phone, text: l10n.supportWhatsAppMessage);
    return (
      call: call == null ? null : () => open(Uri.parse(call)),
      whatsApp: whatsApp == null ? null : () => open(Uri.parse(whatsApp)),
    );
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
          final help = _helpActions(l10n);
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
                  onShowLines: _openLines,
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
                SpecialRequestRow(note: _viewModel.note, onOpen: _openNote),
                const SizedBox(height: AppSpacing.lg),
                PaymentMethodSection(pickup: pickup),
                if (summary.cancelWindowMinutes != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  CancelWindowNote(
                    windowMinutes: summary.cancelWindowMinutes!,
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                CheckoutHelpRow(
                  onCall: help.call,
                  onWhatsApp: help.whatsApp,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) {
          if (_viewModel.placedOrder != null || _viewModel.isEmpty) {
            return const SizedBox.shrink();
          }
          return CheckoutBar(
            child: CheckoutActions(
              totalPiasters: _viewModel.summary.totalPiasters,
              placing: _viewModel.placing,
              refreshing: _viewModel.refreshing || _viewModel.quoteReading,
              linesChanged: _viewModel.linesChanged,
              failed: _viewModel.placementFailed,
              failureCode: _viewModel.placementFailureCode,
              needsAddress: _viewModel.needsAddress,
              needsProfile: _viewModel.needsProfile,
              canFixProfile:
                  widget.orderPlacement != null &&
                  widget.locationService != null,
              pricingFailed: _viewModel.quoteFailed,
              onPlaceOrder: _viewModel.placeOrder,
              onAddAddress: _addAddress,
              onOpenProfileGate: _openProfileGate,
            ),
          );
        },
      ),
    );
  }
}
