import 'package:flutter/foundation.dart';

/// The order-level special request as the customer types it, before the order
/// exists. Kept out of the view model so the view model stays about the order;
/// the note itself goes to `place_order` as `p_note` and lands in orders.note
/// (0232).
class CheckoutNote extends ChangeNotifier {
  String _note = '';

  /// The customer's words for the whole order; empty when they wrote none.
  String get note => _note;

  /// Keeps the note and tells the screen, so the row shows the words back.
  void set(String value) {
    if (value == _note) return;
    _note = value;
    notifyListeners();
  }

  /// The order went through, so the note is spent.
  void clear() => _note = '';
}
