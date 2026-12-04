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
import 'widgets/cart_fee_card.dart';
import 'widgets/cart_line_tile.dart';
import 'widgets/deliver_to_card.dart';
import 'widgets/fulfilment_choice.dart';
import 'widgets/pickup_point_card.dart';
import 'widgets/payment_row.dart';
import 'widgets/promo_row.dart';
import 'widgets/special_request_field.dart';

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
    this.orderPlacement,
    this.locationService,
    this.initialPromoCode,
    required this.addressLine,
    required this.etaLine,
    this.viewModel,
    this.onAddMoreItems,
    this.onBrowseVendors,
    this.onTrackOrder,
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

  /// How an address is saved, when the customer has none. Null on a build
  /// without a backend: the cart then shows the plain error line.
  final OrderPlacement? orderPlacement;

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
        );
    _noteController = TextEditingController(text: _viewModel.note)
      ..addListener(() => _viewModel.setNote(_noteController.text));
    final initialCode = widget.initialPromoCode;
    _promoController = TextEditingController(text: initialCode);
    if (initialCode != null) _viewModel.applyPromo(initialCode);
  }

  @override
  void dispose() {
    _noteController.dispose();
    _promoController.dispose();
    // dispose only self-created view models, never injected ones
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  /// The customer has no address: save one, then place the order again, which
  /// now has somewhere to go.
  /// The complete-profile gate: it asks only for what is missing and returns
  /// when nothing is, so checkout retries the placement with the order ready.
  Future<void> _openProfileGate() async {
    final placement = widget.orderPlacement;
    final service = widget.locationService;
    if (placement == null || service == null) return;
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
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
      MaterialPageRoute<CustomerAddress>(
        builder: (_) =>
            AddressScreen(placement: placement, locationService: service),
      ),
    );
    if (saved != null) await _viewModel.placeOrder();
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
            // live region so screen readers announce the success (N4)
            return Semantics(
              container: true,
              liveRegion: true,
              child: AppEmptyState(
                icon: Icons.check_circle_outline,
                title: l10n.orderPlacedTitle,
                message: l10n.orderPlacedMessage(
                  AppNumberFormat.digitsOf(placed.displayId, lang),
                ),
                actionLabel: l10n.orderPlacedTrack,
                // filled primary: this is the only way out (N3)
                primaryAction: true,
                onAction:
                    widget.onTrackOrder ??
                    () => Navigator.of(context).maybePop(),
              ),
            );
          }
          if (_viewModel.isEmpty) {
            return AppEmptyState(
              icon: Icons.shopping_cart_outlined,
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
                    addressLine: widget.addressLine,
                    etaLine: widget.etaLine,
                  ),
                const SizedBox(height: AppSpacing.md),
                const SizedBox(height: AppSpacing.lg),
                for (final part in _viewModel.parts) ...[
                  Text(
                    part.vendor.name(lang),
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: AppFontWeights.emphasis),
                  ),
                  for (final line in part.lines)
                    CartLineTile(
                      line: line,
                      onChanged: (quantity) => _viewModel.setQuantity(
                        part.vendor.id,
                        line.product.id,
                        quantity,
                      ),
                    ),
                ],
                TextButton(
                  onPressed:
                      widget.onAddMoreItems ??
                      () => Navigator.of(context).maybePop(),
                  child: Text(l10n.addMoreItems),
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
                PaymentRow(pickup: pickup),
                const SizedBox(height: AppSpacing.md),
                Text(
                  l10n.freeCancelNote,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_viewModel.placementFailed) ...[
                  Text(
                    _viewModel.needsAddress
                        ? l10n.addressNeedOne
                        : l10n.orderPlaceFailed,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.error),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_viewModel.needsAddress &&
                    widget.orderPlacement != null &&
                    widget.locationService != null) ...[
                  AppButton(
                    label: l10n.addressAddTitle,
                    kind: AppButtonKind.secondary,
                    onPressed: _addAddress,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_viewModel.needsProfile &&
                    widget.orderPlacement != null &&
                    widget.locationService != null) ...[
                  AppButton(
                    label: l10n.addressAddTitle,
                    kind: AppButtonKind.secondary,
                    onPressed: _openProfileGate,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                AppButton(
                  label: l10n.placeOrder(
                    l10n.moneyAmount(
                      AppNumberFormat.egpFromPiasters(
                        _viewModel.totalPiasters,
                        lang,
                      ),
                      l10n.currencyEgp,
                    ),
                  ),
                  loading: _viewModel.placing,
                  onPressed: _viewModel.placeOrder,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  l10n.cashOnlyNote,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                Text(
                  l10n.needHelpWhatsApp,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontWeight: AppFontWeights.emphasis),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
