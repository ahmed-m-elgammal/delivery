import 'package:flutter/foundation.dart';

import '../domain/rider_request.dart';

/// The Account row's state: where the account's request stands, read once when
/// the row appears and again when the request screen closes. The read is the
/// status column alone (`readRole`), because that is all the row needs: no
/// phone, no dates, one column.
///
/// The row is a door rather than a screen, so this is a view model without a
/// screen: the widget renders what it holds and asks it to read, and never
/// calls the repository itself (AGENTS.md rule 1).
class RiderRequestRowViewModel extends ChangeNotifier {
  RiderRequestRowViewModel({required RiderRequestRepository requests})
    : _requests = requests;

  final RiderRequestRepository _requests;

  RiderRequestState? _state;
  bool _disposed = false;

  /// The row the account holds. Null until the first read finishes, and after a
  /// read that failed: the row then keeps its plain line, which is still true.
  RiderRequestState? get state => _state;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// One small read on the Profile screen. A failed read keeps the last answer,
  /// or none, and says nothing: a row is not the place for a message, and the
  /// screen behind it reads for itself.
  Future<void> load() async {
    try {
      final state = await _requests.readRole();
      if (_disposed) return;
      _state = state;
      notifyListeners();
    } on Object {
      // keep what the row already said
    }
  }
}
