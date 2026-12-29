import 'package:flutter/foundation.dart';

import '../domain/cart_repository.dart';
import '../domain/item_options.dart';
import '../domain/item_pricing.dart';
import '../domain/product.dart';
import '../domain/weight_option.dart';
import '../domain/vendor.dart';

/// The item page's state: what the customer has chosen, and what the server
/// says that costs (flow 1.4).
///
/// The one rule this class exists to keep: the price on the page is the
/// server's. Every change to the choices or the quantity asks the server again
/// (price_item_line, 0164), and an answer that arrives after a newer one is
/// dropped, so a fast tapper never sees an older figure win.
class ItemViewModel extends ChangeNotifier {
  ItemViewModel({
    required this.vendor,
    required this.product,
    required this.cartRepository,
    this.pricing,
  }) {
    // a weighed item has nothing to price until an amount is chosen, and asking
    // the server anyway answers weight_amount_required, which the page painted
    // as "we could not price this just now" above the amounts (QA fault 1)
    if (!_waitingForWeight) _readPrice();
  }

  /// True while the customer has not picked an amount for a weighed item.
  bool get _waitingForWeight => product.soldByWeight && _weightOption == null;

  /// The vendor the item belongs to; the cart part it lands in.
  final Vendor vendor;

  /// The variant as the menu sold it. Its id is the variant id.
  final Product product;

  /// Where Add to cart writes.
  final CartRepository cartRepository;

  /// The server's pricing seam; null on a build with no backend (the demo and
  /// the previews), where the page shows the menu's own price.
  final ItemPricing? pricing;

  /// The quantity the page starts at.
  static const int maxQuantity = 99;

  final Map<String, Set<String>> _chosen = {};
  int _quantity = 1;

  /// The amount the customer picked for a weighed item, or null before one is
  /// picked. A weighed line is priced from it (0369), so Add stays closed until
  /// the server has priced that exact amount.
  WeightOption? _weightOption;
  ItemLinePrice? _price;

  /// The selection [_price] answers for. A read in flight leaves the previous
  /// answer in place, so the figure the customer reads never blinks; Add stays
  /// closed until the answer on screen is the one for what is selected now,
  /// because the alternative is a cart line the customer did not choose.
  List<String>? _pricedOptionIds;
  int? _pricedQuantity;
  String? _pricedWeightOptionId;
  bool _pricing = false;
  bool _priceFailed = false;
  String? _priceError;
  int _token = 0;
  bool _disposed = false;

  /// The groups this item is sold with, in the order the vendor sorted them.
  List<ItemOptionGroup> get groups => product.optionGroups;

  /// The amounts this item is sold in, in the shop's order. Empty on a plain
  /// item.
  List<WeightOption> get weightOptions => product.weightOptions;

  /// The amount picked, or null.
  WeightOption? get weightOption => _weightOption;

  /// True when [option] is the amount picked.
  bool isWeightChosen(WeightOption option) => _weightOption?.id == option.id;

  /// Picks the amount a weighed line is for. A tap on the picked one keeps it:
  /// a weighed line is always one amount, never none.
  void chooseWeight(WeightOption option) {
    if (_weightOption?.id == option.id) return;
    _weightOption = option;
    _emit();
    _readPrice();
  }

  int get quantity => _quantity;

  /// True while a price is being read; the button keeps the last figure it had
  /// rather than flashing an empty one.
  bool get priceReading => _pricing;

  /// True when the last read failed for a reason that is not "answer this group
  /// first" (a dead connection, a refused selection).
  bool get priceFailed => _priceFailed;

  /// The server's own code for the last refusal, so the screen can say what
  /// happened without printing server prose.
  String? get priceErrorCode => _priceError;

  /// The server's answer for the current configuration, or null while a
  /// required group is unanswered or the last read failed.
  ItemLinePrice? get price => _price;

  /// True when the server priced exactly what is selected now.
  bool get priceIsExact => _priced != null;

  /// The last answer, but only while it is the answer for the current choices
  /// and quantity: a stale figure is never shown as this line's price and never
  /// reaches the cart.
  ItemLinePrice? get _priced =>
      _price != null &&
          _pricedQuantity == _quantity &&
          _pricedWeightOptionId == _weightOption?.id &&
          listEquals(_pricedOptionIds, optionIds)
      ? _price
      : null;

  /// What one unit costs: the server's price when it answered for this
  /// selection, else the variant's own price from the live menu. The second is
  /// a floor, and the screen says "from" when it shows it.
  int get unitPricePiasters =>
      _priced?.unitPricePiasters ?? product.pricePiasters;

  /// What the whole line costs at this quantity, as the server multiplied it,
  /// or null when the selection is not priced yet.
  int? get lineTotalPiasters => _priced?.lineTotalPiasters;

  /// The choices made, in group order, as the server listed them.
  List<String> get optionIds => [
    for (final group in groups) ...?_chosen[group.id],
  ];

  /// The chosen options with the add-on the server resolved for this variant.
  List<ChosenOption> get chosenOptions => _priced?.options ?? const [];

  /// How many of [group] are chosen right now.
  int chosenCount(ItemOptionGroup group) => _chosen[group.id]?.length ?? 0;

  /// True when [option] is one of the customer's choices.
  bool isChosen(ItemOptionGroup group, ItemOption option) =>
      _chosen[group.id]?.contains(option.id) ?? false;

  /// A group the customer still has to answer, or null when every required
  /// group has one.
  ItemOptionGroup? get unansweredGroup {
    for (final group in groups) {
      if (chosenCount(group) < group.minSelect) return group;
    }
    return null;
  }

  /// True when the item can go in the cart: it is on sale, every required group
  /// is answered, the server priced this exact selection, and it did not say
  /// the selection is unavailable.
  ///
  /// The price has to be the server's, so a failed read keeps Add closed: the
  /// alternative is a line in the cart with no choices recorded and the base
  /// price shown for a configured item.
  /// A build with no pricing seam (the demo and the previews) has no server to
  /// ask, so the menu's own price is the only figure there is and the line is
  /// addable once its required choices are answered.
  bool get canAdd =>
      !product.soldOut &&
      !product.optionsUnsellable &&
      unansweredGroup == null &&
      // a weighed item with no amount picked has no price to charge: the shop's
      // amounts are what a line names, so nothing is added until one is picked
      (!product.soldByWeight ||
          (_weightOption != null && !product.weightAmountsMissing)) &&
      (_priced != null || pricing == null) &&
      (_priced?.available ?? true);

  /// Picks or unpicks one choice. A single-answer group swaps its answer; a
  /// multiple-answer group stops at its limit instead of silently dropping
  /// someone else's pick.
  void toggle(ItemOptionGroup group, ItemOption option) {
    if (!option.isAvailable) return;
    final chosen = _chosen.putIfAbsent(group.id, () => <String>{});
    if (chosen.contains(option.id)) {
      chosen.remove(option.id);
    } else if (group.kind == ItemOptionKind.single) {
      chosen
        ..clear()
        ..add(option.id);
    } else if (!group.isFull(chosen.length)) {
      chosen.add(option.id);
    } else {
      return;
    }
    _emit();
    _readPrice();
  }

  /// The quantity stepper; 1..[maxQuantity].
  void setQuantity(int value) {
    final next = value.clamp(1, maxQuantity);
    if (next == _quantity) return;
    _quantity = next;
    _emit();
    _readPrice();
  }

  /// Writes the line to the cart with the choices and the server's price. The
  /// price is for display only: checkout prices the order again.
  void addToCart() {
    if (!canAdd) return;
    final priced = _priced;
    cartRepository.addItem(
      vendor,
      product,
      options: priced?.options ?? const [],
      // without a seam there is no server figure: the menu's price is the line,
      // except on a weighed item, where the menu's price is the kilo price and
      // standing it in for an amount would charge a kilo for 500 g
      unitPricePiasters:
          priced?.unitPricePiasters ??
          (product.soldByWeight ? null : product.pricePiasters),
      quantity: _quantity,
      weightOption: _weightOption,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  /// Asks the server what this configuration costs. No pricing seam (a demo or
  /// a preview build) leaves the menu's price in place.
  Future<void> _readPrice() async {
    final seam = pricing;
    if (seam == null) return;
    if (_waitingForWeight) {
      // nothing to ask: an amount is what a weighed line is priced from
      _price = null;
      _pricedOptionIds = null;
      _pricedQuantity = null;
      _pricedWeightOptionId = null;
      _priceFailed = false;
      _priceError = null;
      _emit();
      return;
    }
    final token = ++_token;
    _pricing = true;
    _priceFailed = false;
    _priceError = null;
    _emit();
    try {
      final answer = await seam.priceLine(
        variantId: product.id,
        optionIds: optionIds,
        quantity: _quantity,
        weightOptionId: _weightOption?.id,
      );
      if (token != _token) return;
      _price = answer;
      // the selection this answer belongs to, so a later tap cannot ride on it
      _pricedOptionIds = optionIds;
      _pricedQuantity = _quantity;
      _pricedWeightOptionId = _weightOption?.id;
    } on ItemPriceFailure catch (failure) {
      if (token != _token) return;
      _price = null;
      _pricedOptionIds = null;
      _pricedQuantity = null;
      _pricedWeightOptionId = null;
      // a required group with no answer yet is the page asking, not a fault
      if (!failure.code.endsWith('group_min')) {
        _priceFailed = true;
        _priceError = failure.code;
      }
    } on Object {
      if (token != _token) return;
      _price = null;
      _pricedOptionIds = null;
      _pricedQuantity = null;
      _pricedWeightOptionId = null;
      _priceFailed = true;
    }
    if (token != _token) return;
    _pricing = false;
    _emit();
  }

  /// The error-state retry: read the price again for what is on screen.
  Future<void> retry() async {
    _priceFailed = false;
    _emit();
    await _readPrice();
  }
}
