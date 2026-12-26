import 'package:flutter/foundation.dart';

/// The slot the customer chose for a scheduled order (0352), or null for an
/// order placed for now.
///
/// Its own collaborator rather than two fields on the cart's view model, for the
/// same reason [CartPromo] and [CartQuoteReader] are: the cart screen is one
/// screen with several independent answers on it.
class CheckoutSchedule extends ChangeNotifier {
  CheckoutSchedule({required VoidCallback onChanged}) : _onChanged = onChanged;

  final VoidCallback _onChanged;

  /// The chosen slot, or null.
  DateTime? get slot => _slot;
  DateTime? _slot;

  /// The picker's one write. A slot in the past is not a slot, so it is refused
  /// here as well as by the server's floor.
  void set(DateTime? slot) {
    if (slot == _slot) return;
    if (slot != null && !slot.isAfter(DateTime.now())) return;
    _slot = slot;
    _onChanged();
  }

  /// A placed order spends its slot: the next cart must not inherit it.
  void clear() => _slot = null;
}
