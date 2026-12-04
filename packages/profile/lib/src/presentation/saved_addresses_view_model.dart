import 'package:flutter/foundation.dart';

import '../domain/address_repository.dart';
import '../domain/saved_address.dart';

/// Saved addresses screen state. The view renders this and forwards taps.
class SavedAddressesViewModel extends ChangeNotifier {
  SavedAddressesViewModel({required this._repository});

  final AddressRepository _repository;

  List<SavedAddress>? _addresses;
  bool _failed = false;
  bool _busy = false;
  bool _actionFailed = false;
  bool _disposed = false;

  /// Null until the first load finishes.
  List<SavedAddress>? get addresses => _addresses;
  bool get failed => _failed;
  bool get busy => _busy;

  /// True once after a write failed; the view shows a snackbar and calls
  /// [clearActionFailed].
  bool get actionFailed => _actionFailed;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  void clearActionFailed() => _actionFailed = false;

  Future<void> load() async {
    _failed = false;
    _emit();
    try {
      _addresses = await _repository.fetch();
    } on Object {
      _failed = true;
    }
    _emit();
  }

  Future<void> _run(Future<void> Function() write) async {
    if (_busy) return;
    _busy = true;
    _actionFailed = false;
    _emit();
    try {
      await write();
      _addresses = await _repository.fetch();
    } on Object {
      _actionFailed = true;
    }
    _busy = false;
    _emit();
  }

  Future<void> makeDefault(String id) => _run(() => _repository.setDefault(id));

  Future<void> remove(String id) => _run(() => _repository.delete(id));
}
