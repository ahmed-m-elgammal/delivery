import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:promo/promo.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/cart_localizations.dart';
import 'address_screen.dart';
import 'profile_gate_screen.dart';
import 'cart_view_model.dart';
import 'widgets/address_picker_sheet.dart';
import 'widgets/cart_fee_card.dart';
import 'widgets/checkout_footnotes.dart';
import 'widgets/checkout_lines.dart';
import 'widgets/checkout_actions.dart';
import 'widgets/cart_placed_state.dart';
import 'widgets/deliver_to_card.dart';
import 'widgets/fulfilment_choice.dart';
import 'widgets/pickup_point_card.dart';
import 'widgets/promo_row.dart';
import 'widgets/special_request_field.dart';
import 'widgets/support_footer.dart';

/// Cart screen: checkout is the cart itself (tasks 5.24), built from
/// wireframe 3-checkout. Single-vendor by default; placing an order
/// writes through the orders seam and swaps to a success state (the
/// tracking screen is a later slice, tasks 5.12). Guests never reach
/// this screen: every cart entry routes to sign-in first
/// (Ali 52467270).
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
    this.support = noCartSupport,
    super.key,
  });

  /// The shared cart seam instance from the composition root
  /// (reviewer condition 4: badge, cart bar and this screen read and
  /// mutate one instance).
  final CartRepository cartRepository;

  /// The promo validation seam from the composition root (same
  /// single-instance rule as the cart repository).
  final PromoRepository promoRepository;

  /// The orders seam placement writes through, from the composition
  /// root (same single-instance rule as the cart repository).
  final OrdersRepository ordersRepository;

  /// The live menu the cart re-reads when it opens, so the prices and the
  /// delivery fee on screen are the ones the server will charge. Null on a
  /// build without a backend.
  final CatalogRepository? catalog;

  /// Who prices the fee the cart shows (0079); null on a build without one.
  final CartQuoteSource? quoteSource;

  /// How an address is saved, when the customer has none. Null on a build
  /// without a backend: the cart then shows the plain error line.
  final OrderPlacement? orderPlacement;

  /// The customer's saved addresses, so checkout can show the one this order
  /// goes to and let them pick another. Null on a build without a backend.
  final AddressBook? addressBook;

  /// Where the device is, for the address screen. Null on a build without a
  /// backend, for the same reason.
  final LocationService? locationService;

  /// A code the customer picked on a home promo (tasks 5.3); applied
  /// once when the cart opens.
  final String? initialPromoCode;

  /// Already-localized fixture address lines (location module later).
  final String addressLine;
  final String etaLine;

  /// Test hook; null creates the real view model.
  final CartViewModel? viewModel;

  /// "Add more items" returns to where the user came from; null pops.
  final VoidCallback? onAddMoreItems;

  /// Empty-state action; null pops.
  final VoidCallback? onBrowseVendors;

  /// Success-state action: open order tracking (tasks 5.12); null
  /// pops back home.
  final VoidCallback? onTrackOrder;

  /// The footer's support number and link launcher; neither draws no row.
  final CartSupport support;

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

  /// The customer has no address: save one, then place the order again, which
  /// now has somewhere to go.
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
  /// offers the address screen for a new one. The pick is what the fee and the
  /// order are priced against, so it goes through the view model.
  Future<void> _changeAddress() async {
    final answer = await AppBottomSheet.show<String>(
      context,
      isScrollControlled: true,
      child: AddressPickerSheet(
        addresses: _viewModel.addresses,
        selectedId: _viewModel.selectedAddress?.id,
      ),
    );
    if (!mounted || answer == null) return;
    if (answer == AddressPickerSheet.addNew) {
      await _addNewAddress();
      return;
    }
    _viewModel.selectAddress(answer);
  }

  /// A new address saved from checkout becomes the one this order goes to; the
  /// customer came here to change the address, not to fill the profile.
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
            return AppEmptyState(
              title: l10n.emptyCartTitle,
              message: l10n.emptyCartMessage,
              actionLabel: l10n.browseVendors,
              onAction:
                  widget.onBrowseVendors ??
                  () => Navigator.of(context).maybePop(),
            );
          }
          // capped centered column on tablets (Ali 52780749)
          final pickup = _viewModel.pickup;
          final vendor = _viewModel.parts.first.vendor;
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
                    onChange: _viewModel.canPickAddress
                        ? _changeAddress
                        : null,
                  ),
                const SizedBox(height: AppSpacing.md),
                const SizedBox(height: AppSpacing.lg),
                CheckoutLines(
                  parts: _viewModel.parts,
                  onQuantity: _viewModel.setQuantity,
                  onAddMore:
                      widget.onAddMoreItems ??
                      () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(height: AppSpacing.sm),
                CartFeeCard(
                  itemsSubtotalPiasters: _viewModel.itemsSubtotalPiasters,
                  showDelivery: !pickup,
                  deliveryPiasters: _viewModel.deliveryPiasters,
                  discountPiasters: _viewModel.discountPiasters,
                  totalPiasters: _viewModel.totalPiasters,
                ),
                const SizedBox(height: AppSpacing.md),
                PromoRow(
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
                  onApply: () => _viewModel.applyPromo(_promoController.text),
                  onRemove: () {
                    _viewModel.removePromo();
                    _promoController.clear();
                  },
                  onTextChanged: _viewModel.promoTextChanged,
                ),
                const SizedBox(height: AppSpacing.md),
                SpecialRequestField(controller: _noteController),
                const SizedBox(height: AppSpacing.md),
                CheckoutFootnotes(
                  pickup: pickup,
                  actions: CheckoutActions(
                    totalPiasters: _viewModel.totalPiasters,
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
                    onPlaceOrder: _viewModel.placeOrder,
                    onAddAddress: _addAddress,
                    onOpenProfileGate: _openProfileGate,
                  ),
                  // help stays one tap away before the order exists too
                  support: widget.support,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
