import 'package:flutter/foundation.dart';

/// Base class for every ViewModel (task 0.3, AGENTS.md rule 1).
/// ViewModels never import widgets or BuildContext and are unit-testable
/// with plain Dart.
abstract class ViewModel extends ChangeNotifier {
  bool _busy = false;
  String? _errorKey;

  bool get busy => _busy;

  /// Localization key of the current error, null when there is none.
  String? get errorKey => _errorKey;

  Future<T> runBusy<T>(Future<T> Function() action) async {
    _busy = true;
    _errorKey = null;
    notifyListeners();
    try {
      return await action();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void setErrorKey(String? key) {
    _errorKey = key;
    notifyListeners();
  }
}
