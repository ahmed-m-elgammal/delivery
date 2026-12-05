import 'package:flutter/foundation.dart';

import '../domain/settings_data.dart';
import '../domain/settings_repository.dart';

/// Settings screen state (tasks 1.19). The view renders this and
/// forwards events; navigation and the app locale stay with the
/// composition root through the screen's callbacks.
class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel({required this._repository});

  final SettingsRepository _repository;

  SettingsData? _data;
  bool _failed = false;
  bool _busy = false;
  bool _actionFailed = false;
  bool _disposed = false;

  SettingsData? get data => _data;

  /// True when the last load failed (view shows the error state).
  bool get failed => _failed;

  /// True while a write is in flight; the view disables the controls.
  bool get busy => _busy;

  /// True once after a write failed; the view shows a snackbar and
  /// calls [clearActionFailed].
  bool get actionFailed => _actionFailed;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    _failed = false;
    _emit();
    try {
      _data = await _repository.fetchSettings();
    } on Object {
      _failed = true;
    }
    _emit();
  }

  void clearActionFailed() => _actionFailed = false;

  /// Runs one write; returns whether it succeeded.
  Future<bool> _run(
    Future<void> Function() write, [
    VoidCallback? apply,
  ]) async {
    if (_busy) return false;
    _busy = true;
    _actionFailed = false;
    _emit();
    var ok = true;
    try {
      await write();
      apply?.call();
    } on Object {
      ok = false;
      _actionFailed = true;
    }
    _busy = false;
    _emit();
    return ok;
  }

  Future<bool> setLanguage(String code) {
    final current = _data;
    if (current == null) return Future.value(false);
    if (current.languageCode == code) {
      // The row already looks selected, and it must still apply: the saved
      // value and the language the app is rendering in can disagree, and
      // returning false here made the selected row impossible to apply by
      // tapping it. Nothing to write, because the value is already this.
      return Future.value(true);
    }
    return _run(
      () => _repository.setLanguage(code),
      () => _data = current.copyWith(languageCode: code),
    );
  }

  Future<void> setNotifications({required bool enabled}) {
    final current = _data;
    if (current == null) return Future.value();
    return _run(
      () => _repository.setNotificationsEnabled(enabled: enabled),
      () => _data = current.copyWith(notificationsEnabled: enabled),
    );
  }

  Future<bool> signOut() => _run(_repository.signOut);

  Future<bool> deleteAccount() => _run(_repository.deleteAccount);
}
