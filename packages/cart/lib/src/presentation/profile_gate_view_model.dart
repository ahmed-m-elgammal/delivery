import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';

/// The complete-profile gate at place time (0039). It asks only for what the
/// customer is actually missing, saves what they typed, and closes once
/// nothing is missing. The view renders this and forwards events; no business
/// logic or navigation lives in the view.
class ProfileGateViewModel extends ChangeNotifier {
  ProfileGateViewModel(
    this._placement,
    this._locationService, {
    this.defaultLabel,
  });

  final OrderPlacement _placement;
  final LocationService _locationService;

  /// The name saved with an address when the customer leaves the address name
  /// blank.
  String? defaultLabel;

  ProfileStatus? _status;
  bool _loading = true;
  bool _saving = false;
  String? _failureCode;
  bool _done = false;
  bool _profileSaved = false;
  bool _asksPhone = false;

  String _name = '';
  String _phone = '';
  String _line = '';
  String _label = '';
  LocationFix? _fix;
  bool _locating = false;
  bool _locationMissing = false;
  bool _disposed = false;

  /// What the backend says is missing; null until the first answer.
  ProfileStatus? get status => _status;

  bool get loading => _loading;
  bool get saving => _saving;

  /// The backend's own code for a refused save, so the view shows a localized
  /// line instead of server prose.
  String? get failureCode => _failureCode;

  /// True once nothing is missing: the view pops and checkout retries.
  bool get done => _done;

  /// True once the profile half of a save has landed in this screen's life.
  ///
  /// The save is two calls (0039's save_profile, then 0175's add_address), and
  /// the second can be refused after the first succeeded. When that happens the
  /// name and phone are stored, so the screen keeps showing them and says which
  /// half is left instead of telling the customer nothing saved.
  bool get profileSaved => _profileSaved;

  /// The number the address would carry, as the backend will receive it: what
  /// the customer typed, else what the profile answered with.
  String get phoneToSend {
    final typed = phoneForServer(_phone).trim();
    return typed.isNotEmpty ? typed : phoneForServer(_status?.phoneValue ?? '');
  }

  /// True when the phone field has to be on screen.
  ///
  /// profile_status (0039:83-93) answers with four booleans and never with the
  /// saved values, so a customer whose profile is complete and who has no
  /// address arrives here with nothing in [_phone]. The address still needs a
  /// number a rider can dial, so without asking, add_address would refuse with
  /// `invalid_phone` and point at a field that is not on the screen - a loop
  /// with no exit. The gate asks for the number in that case instead.
  ///
  /// Deliberately latched rather than computed from the current value. A rule
  /// that followed it would take the field away the moment the number became
  /// sendable - on the seventh digit of an Egyptian number - with the focus and
  /// the keyboard, and leave a truncated number savable. It is decided once,
  /// from what the backend said, and only ever turns on.
  bool get asksPhone => _asksPhone;

  /// True when the phone field is shown only to be read: the profile half of
  /// this save landed with a number the server accepted.
  bool get phoneIsLocked => _profileSaved && isSendablePhone(phoneToSend);

  bool get needsName => _status?.needsName ?? false;
  bool get needsPhone => _status?.needsPhone ?? false;
  bool get needsAddress => _status?.needsAddress ?? false;

  String get name => _name;
  String get phone => _phone;
  String get line => _line;
  String get label => _label;
  LocationFix? get fix => _fix;
  bool get locating => _locating;
  bool get locationMissing => _locationMissing;

  /// Why the save button is disabled, so the screen can say it in words
  /// instead of showing a grey button the customer has to guess about.
  ///
  /// No point is not one of the reasons (0175): a customer who gives no fix
  /// still saves the typed address, and [savesWithoutPoint] is what the screen
  /// says about that instead of holding the button off.
  ProfileGateBlock? get block {
    if (_saving || _loading) return null;
    if (needsName && _name.trim().isEmpty) return ProfileGateBlock.name;
    if (asksPhone && _phone.trim().isEmpty) return ProfileGateBlock.phone;
    if (needsAddress && _line.trim().isEmpty) {
      return ProfileGateBlock.addressLine;
    }
    return null;
  }

  /// True when every field the screen is asking for is filled.
  bool get canSave {
    if (_saving || _loading) return false;
    if (needsName && _name.trim().isEmpty) return false;
    if (asksPhone && _phone.trim().isEmpty) return false;
    if (needsAddress && _line.trim().isEmpty) return false;
    return needsName || needsPhone || needsAddress || asksPhone;
  }

  /// True when the address this save writes will carry no point (0175), so the
  /// screen can say what that means while the button is still in front of the
  /// customer. Nothing is said before a line is typed: a warning over an empty
  /// field is noise, not a choice.
  bool get savesWithoutPoint =>
      needsAddress && _fix == null && _line.trim().isNotEmpty;

  /// Decided from the backend's answer, never from what is being typed: the
  /// field has to be asked for when the profile has no phone, or when the
  /// address needs one and the gate holds no number the server would take.
  void _decideAsksPhone() {
    if (needsPhone || (needsAddress && !isSendablePhone(phoneToSend))) {
      _asksPhone = true;
    }
  }

  /// One answer for the whole gate, asked once when the screen opens.
  Future<void> load() async {
    try {
      _status = await _placement.profileStatus();
      _failureCode = null;
      _prefill();
      _decideAsksPhone();
    } on OrderFailure catch (failure) {
      _failureCode = failure.code;
    } catch (_) {
      _failureCode = 'profile_status:failed';
    }
    _loading = false;
    _maybeDone();
    _emit();
  }

  /// What the backend already has is what the fields start with.
  void _prefill() {
    final status = _status;
    if (status == null) return;
    if (status.nameValue != null && _name.isEmpty) _name = status.nameValue!;
    if (status.phoneValue != null && _phone.isEmpty) {
      _phone = status.phoneValue!;
    }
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

  void setLine(String value) {
    if (value == _line) return;
    _line = value;
    _failureCode = null;
    _emit();
  }

  void setLabel(String value) {
    if (value == _label) return;
    _label = value;
    _failureCode = null;
    _emit();
  }

  /// "Use my current location": asks the device once, on the customer's tap.
  Future<void> useMyLocation() async {
    if (_locating) return;
    _locating = true;
    _locationMissing = false;
    _emit();
    final fix = await _locationService.currentFix();
    _locating = false;
    _locationMissing = fix == null || !fix.isUsable;
    _fix = _locationMissing ? null : fix;
    _emit();
  }

  /// Saves what the customer filled in: the profile first, then the address.
  /// Each call is idempotent, so a failure halfway leaves the saved half saved.
  Future<void> save() async {
    if (!canSave) return;
    _saving = true;
    _failureCode = null;
    _emit();
    try {
      // the digits, not the shapes the Arabic keypad produced: the backend
      // stores ASCII digits and refuses anything else (0039:145-149), which
      // was an unwinnable loop for a customer who typed the number in Arabic
      final phone = phoneToSend;
      if (needsName || needsPhone) {
        _status = await _placement.saveProfile(
          name: needsName ? _name.trim() : null,
          phone: needsPhone ? phone : null,
        );
        _profileSaved = true;
        _decideAsksPhone();
      }
      final fix = _fix;
      if (needsAddress) {
        // the address carries the number a rider dials: the one on the profile
        final addressPhone = phone;
        await _placement.addAddress(
          line: _line.trim(),
          phone: addressPhone,
          latitude: fix?.latitude,
          longitude: fix?.longitude,
          label: _label.trim().isEmpty ? defaultLabel : _label.trim(),
        );
        _status = await _placement.profileStatus();
      }
    } on OrderFailure catch (failure) {
      _failureCode = failure.code;
    } catch (_) {
      _failureCode = 'profile:failed';
    }
    _saving = false;
    _maybeDone();
    _emit();
  }

  void _maybeDone() {
    if (_status?.nothingMissing ?? false) _done = true;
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

/// What is still stopping the save, one reason at a time. A missing point is
/// not one of them since 0175.
enum ProfileGateBlock { name, phone, addressLine }
