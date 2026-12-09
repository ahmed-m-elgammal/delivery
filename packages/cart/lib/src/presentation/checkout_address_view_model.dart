import 'package:flutter/foundation.dart';

import 'package:orders/orders.dart';

/// The address this order goes to, and the ones it could go to instead.
///
/// Checkout shows one address, so this holds the list, the pick and nothing
/// else. The cart re-prices and places against [selected], which is what makes
/// the address on screen the address the order uses rather than a label next to
/// the default one.
class CheckoutAddressViewModel extends ChangeNotifier {
  CheckoutAddressViewModel({this.book});

  /// Who the addresses come from. Null on a build with no backend: the cart
  /// then shows a fixture line and offers no picker, because there is nothing
  /// to pick from and nowhere to send the choice.
  final AddressBook? book;

  List<CustomerAddress> _addresses = const [];
  CustomerAddress? _selected;
  bool _loading = false;
  bool _failed = false;
  bool _disposed = false;

  /// Every address the customer saved, the default first.
  List<CustomerAddress> get addresses => _addresses;

  /// The address this order goes to, or null when the customer has none saved
  /// (or there is no backend to ask).
  CustomerAddress? get selected => _selected;

  /// True while the list is being read.
  bool get loading => _loading;

  /// True when the read failed. The pick is left alone, so an order that was
  /// ready to place still is.
  bool get failed => _failed;

  /// True when there is a backend to ask, so the customer can change the
  /// address here instead of going into the profile first.
  bool get canPick => book != null;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  /// Reads the saved addresses. The current pick is kept when it still exists,
  /// otherwise the default one is picked; a failed read leaves the pick alone.
  Future<void> load() async {
    final book = this.book;
    if (book == null) return;
    _loading = true;
    _emit();
    try {
      final saved = await book.addresses();
      _addresses = saved;
      _selected = _keepOrDefault(saved);
      _failed = false;
    } on Object {
      _failed = true;
    }
    _loading = false;
    _emit();
  }

  /// Picks one of the saved addresses. An id that is not in the list is
  /// ignored, so the order cannot be pointed at an address the customer cannot
  /// see.
  void select(String id) {
    for (final address in _addresses) {
      if (address.id != id) continue;
      _pick(address);
      return;
    }
  }

  /// An address the customer just saved on the address screen: it becomes the
  /// one this order goes to.
  void adopt(CustomerAddress saved) {
    _addresses = [
      for (final address in _addresses)
        if (address.id != saved.id) address,
      saved,
    ];
    _failed = false;
    _pick(saved);
  }

  /// The current pick when the fresh list still has it, else the default, else
  /// the first: an address the customer can see is always better than none.
  CustomerAddress? _keepOrDefault(List<CustomerAddress> saved) {
    final current = _selected;
    for (final address in saved) {
      if (address.id == current?.id) return address;
    }
    for (final address in saved) {
      if (address.isDefault) return address;
    }
    return saved.isEmpty ? null : saved.first;
  }

  /// Sets the pick and tells the cart, which re-prices and re-places against
  /// it.
  void _pick(CustomerAddress address) {
    if (address.id == _selected?.id) {
      // the same address, re-read: keep the fresher copy without a re-price
      _selected = address;
      return;
    }
    _selected = address;
    _emit();
  }
}
