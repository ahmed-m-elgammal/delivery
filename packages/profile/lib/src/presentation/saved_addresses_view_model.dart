import 'package:flutter/foundation.dart';

import '../domain/address_repository.dart';
import '../domain/address_write_failure.dart';
import '../domain/saved_address.dart';

/// Saved addresses screen state. The view renders this and forwards taps.
class SavedAddressesViewModel extends ChangeNotifier {
  SavedAddressesViewModel({required this._repository});

  final AddressRepository _repository;

  List<SavedAddress>? _addresses;
  bool _failed = false;
  bool _busy = false;
  bool _actionFailed = false;
  String? _actionFailure;
  bool _disposed = false;

  /// Null until the first load finishes.
  List<SavedAddress>? get addresses => _addresses;
  bool get failed => _failed;
  bool get busy => _busy;

  /// True once after a write failed; the view shows a snackbar and calls
  /// [clearActionFailed].
  bool get actionFailed => _actionFailed;

  /// Why the last write failed, so the snackbar can say the cause instead of
  /// one line for all of them. Null before a failure.
  String? get actionFailure => _actionFailure;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  void clearActionFailed() {
    _actionFailed = false;
    _actionFailure = null;
  }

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
    _actionFailure = null;
    _emit();
    try {
      await write();
      _addresses = await _repository.fetch();
    } on AddressWriteFailure catch (failure) {
      _actionFailed = true;
      _actionFailure = failure.code;
      // the delete went through and only the default behind it did not: the
      // list has to show the row gone, or the customer reads the opposite
      if (failure.code == AddressWriteFailure.defaultAfterDelete) {
        await _reload();
      }
    } on Object {
      // offline, or a failure that never named a cause
      _actionFailed = true;
      _actionFailure = AddressWriteFailure.failed;
    }
    _busy = false;
    _emit();
  }

  /// Reads the list again without touching the busy flag or the failure.
  Future<void> _reload() async {
    try {
      _addresses = await _repository.fetch();
    } on Object {
      // the failure already on screen is the one worth saying
    }
  }

  Future<void> makeDefault(String id) => _run(() => _repository.setDefault(id));

  Future<void> remove(String id) => _run(() => _repository.delete(id));
}
