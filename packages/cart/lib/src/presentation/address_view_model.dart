import 'package:flutter/foundation.dart';

import 'package:location/location.dart';
import 'package:orders/orders.dart';

import '../domain/address_line.dart';

/// Address screen state: the form, the device fix, and the save. The view
/// renders this and forwards events; no business logic or navigation lives in
/// the view (MVVM audit).
class AddressViewModel extends ChangeNotifier {
  AddressViewModel(this._placement, this._locationService);

  final OrderPlacement _placement;
  final LocationService _locationService;

  String _line = '';
  String _phone = '';
  String _label = '';
  String _floor = '';
  String _apartment = '';
  String _landmark = '';
  String _note = '';
  LocationFix? _fix;
  bool _locating = false;
  bool _saving = false;
  bool _locationMissing = false;
  String? _failureCode;
  CustomerAddress? _saved;
  bool _disposed = false;

  String get line => _line;
  String get phone => _phone;
  String get label => _label;

  /// The four parts of the door (0156). Empty is how the form says "not
  /// given": the save sends null for each, so the server stores one spelling.
  String get floor => _floor;
  String get apartment => _apartment;
  String get landmark => _landmark;
  String get note => _note;

  /// The device fix the customer took, or null before they take one.
  LocationFix? get fix => _fix;

  /// True while the device is being asked for a fix.
  bool get locating => _locating;

  /// True after a fix attempt that produced nothing: permission refused,
  /// location off, or no signal. The view says so plainly.
  bool get locationMissing => _locationMissing;

  bool get saving => _saving;

  /// The backend's own code for a refused save (`add_address:<code>`), so the
  /// view shows a localized line instead of server prose.
  String? get failureCode => _failureCode;

  /// The saved address, or null before it saved. The view pops with it.
  CustomerAddress? get saved => _saved;

  /// True when the form has enough to try a save: a line that can be an
  /// address and a phone. The line rule is the database's (migration 0086), so
  /// the button does not enable on `25-` and then send the customer to the
  /// server to be told no.
  ///
  /// The point is not part of this (0175): a customer who gives no fix still
  /// saves a typed address, and [savesWithoutPoint] is what the view says about
  /// it before they do.
  bool get canSave => looksLikeAnAddress(_line) && _phone.trim().isNotEmpty;

  /// True when this save will carry no point, so the view can say what that
  /// means while the button is still in front of the customer: the rider has no
  /// pin to route to and will call on arrival.
  bool get savesWithoutPoint => canSave && _fix == null;

  void setLine(String value) {
    if (value == _line) return;
    _line = value;
    _failureCode = null;
    _emit();
  }

  void setPhone(String value) {
    if (value == _phone) return;
    _phone = value;
    _failureCode = null;
    _emit();
  }

  void setLabel(String value) {
    if (value == _label) return;
    _label = value;
    _failureCode = null;
    _emit();
  }

  void setFloor(String value) {
    if (value == _floor) return;
    _floor = value;
    _failureCode = null;
    _emit();
  }

  void setApartment(String value) {
    if (value == _apartment) return;
    _apartment = value;
    _failureCode = null;
    _emit();
  }

  void setLandmark(String value) {
    if (value == _landmark) return;
    _landmark = value;
    _failureCode = null;
    _emit();
  }

  void setNote(String value) {
    if (value == _note) return;
    _note = value;
    _failureCode = null;
    _emit();
  }

  /// A point the customer chose on the map. It is the fix the save sends, so
  /// what the map showed is what the address stores.
  void setPin(LocationFix point) {
    if (!point.isUsable) return;
    _locationMissing = false;
    _failureCode = null;
    if (_fix == point) return;
    _fix = point;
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

  /// Saves through the backend and keeps the result for the view to pop with.
  /// A save with no fix sends no coordinates (0175): the address is the typed
  /// line, and the missing point is what marks it for the rider.
  Future<void> save() async {
    final fix = _fix;
    if (_saving) return;
    _saving = true;
    _failureCode = null;
    _emit();
    try {
      _saved = await _placement.addAddress(
        line: _line.trim(),
        phone: _phone.trim(),
        latitude: fix?.latitude,
        longitude: fix?.longitude,
        label: _label.trim().isEmpty ? null : _label.trim(),
        floor: _blankToNull(_floor),
        apartment: _blankToNull(_apartment),
        landmark: _blankToNull(_landmark),
        note: _blankToNull(_note),
      );
    } on OrderFailure catch (failure) {
      _failureCode = failure.code;
    } catch (_) {
      _failureCode = 'add_address:failed';
    }
    _saving = false;
    _emit();
  }

  /// What the customer typed, or null when they left it blank: the server
  /// stores null for "not given", so an empty field is never sent as ''.
  static String? _blankToNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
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
