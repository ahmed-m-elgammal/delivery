import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import '../domain/profile_save_failure.dart';
import '../domain/settings_repository.dart';

/// The profile editor (Ali 52872670): the customer's name and phone, saved
/// through the same `save_profile` (0039) the checkout gate uses. The view
/// renders this and forwards events; no validation text or navigation lives
/// here.
class ProfileEditViewModel extends ChangeNotifier {
  ProfileEditViewModel({required this._repository});

  final SettingsRepository _repository;

  bool _loading = true;
  bool _failed = false;
  bool _saving = false;
  bool _saved = false;
  String? _failureCode;
  String _name = '';
  String _phone = '';
  bool _disposed = false;

  /// True until the customer's current values are in the fields.
  bool get loading => _loading;

  /// True when the current values could not be read; the view offers a retry.
  bool get failed => _failed;

  bool get saving => _saving;

  /// True once the server took the save: the view pops with it.
  bool get saved => _saved;

  /// The backend's own code for a refused save, so the view shows a localized
  /// line instead of server prose.
  String? get failureCode => _failureCode;

  String get name => _name;
  String get phone => _phone;

  /// The code for a save that failed without the server naming a reason.
  static const failureCodeUnknown = 'save_profile:failed';

  /// Why the save button is disabled, so the screen says it in words instead
  /// of showing a grey button the customer has to guess about.
  ProfileEditBlock? get block {
    if (_loading || _saving) return null;
    if (_name.trim().isEmpty) return ProfileEditBlock.name;
    if (_phone.trim().isEmpty) return ProfileEditBlock.phone;
    return null;
  }

  /// True when both fields carry something to save.
  bool get canSave =>
      !_loading &&
      !_saving &&
      _name.trim().isNotEmpty &&
      _phone.trim().isNotEmpty;

  /// What the customer already has, asked once when the screen opens.
  Future<void> load() async {
    _failed = false;
    _loading = true;
    _emit();
    try {
      final profile = await _repository.fetchProfile();
      _name = profile.name ?? '';
      _phone = profile.phone ?? '';
      _failureCode = null;
    } on Object {
      _failed = true;
    }
    _loading = false;
    _emit();
  }

  void setName(String value) {
    if (value == _name) return;
    _name = value;
    _failureCode = null;
    _emit();
  }

  void setPhone(String value) {
    if (value == _phone) return;
    _phone = value;
    _failureCode = null;
    _emit();
  }

  /// Saves both fields through `save_profile`, which is also the only place
  /// that sets the profile-complete flag, so nothing else has to follow it.
  Future<void> save() async {
    if (!canSave) return;
    _saving = true;
    _failureCode = null;
    _emit();
    try {
      // the digits, not the shapes the Arabic keypad produced: save_profile
      // (0039:145-149) stores ASCII digits and refuses anything else, and this
      // screen refused an Arabic-digit number with no way to learn why
      await _repository.saveProfile(
        name: _name.trim(),
        phone: normalizedPhoneDigits(_phone).trim(),
      );
      _saved = true;
    } on ProfileSaveFailure catch (failure) {
      _failureCode = failure.code;
    } on Object {
      _failureCode = failureCodeUnknown;
    }
    _saving = false;
    _emit();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// What is still stopping the save, one reason at a time.
enum ProfileEditBlock { name, phone }
