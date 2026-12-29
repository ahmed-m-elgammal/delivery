import 'package:flutter/foundation.dart';

import 'package:location/location.dart';
import 'package:orders/orders.dart';

import '../domain/address_autofill.dart';
import '../domain/address_corrections.dart';
import '../domain/address_filler.dart';
import '../domain/address_line.dart';

/// What the form is still missing before Save opens, so the view can say it
/// instead of leaving a dead button with no reason under it.
enum AddressSaveGap { none, line, phone }

/// Address screen state: the form, the device fix, and the save. The view
/// renders this and forwards events; no business logic or navigation lives in
/// the view (MVVM audit).
class AddressViewModel extends ChangeNotifier {
  AddressViewModel(
    this._placement,
    this._locationService, {
    AddressAutofill? autofill,
    AddressBook? book,
  }) : _filler = AddressFiller(
         geocoder: autofill?.geocoder ?? const NoReverseGeocoder(),
         book: book,
         corrections: autofill?.corrections ?? const NoAddressCorrections(),
       ),
       _corrections = autofill?.corrections ?? const NoAddressCorrections();

  final OrderPlacement _placement;
  final LocationService _locationService;

  /// The three sources a point is filled from, in order of what they cost.
  final AddressFiller _filler;

  /// Where a line the customer corrected is kept, so the same spot does not
  /// propose the same wrong thing twice.
  final AddressCorrections _corrections;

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

  /// The line a fill produced, waiting for the view to put it in the field, or
  /// null. The view owns the text controller, so the fill travels through the
  /// view model rather than the other way round.
  String? get filledLine => _filledLine;
  String? _filledLine;

  /// True when the last lookup named the town and no street. The form says so
  /// under the field rather than leaving an empty line the customer cannot tell
  /// apart from a geocoder that never ran.
  bool get cityOnly => _cityOnly;
  bool _cityOnly = false;

  /// The line this form proposed, and the spot it proposed it at. When the
  /// customer saves something else, their words become the answer for that
  /// spot.
  String? _proposed;
  LocationFix? _proposedAt;

  /// True once the customer has typed a line of their own. From then on a fill
  /// that arrives late is dropped: it is their address, not the map's.
  bool _lineTyped = false;

  /// Bumped every time a lookup starts, and compared after its await. A point
  /// can be replaced while the lookup for the previous one is still on the
  /// wire - confirm a pin, then confirm another - and the first answer landing
  /// last would otherwise put the first point's street under the second pin,
  /// with [_proposedAt] pointing at the first point. Saving that stores a
  /// street and coordinates that disagree, which is what the rider navigates
  /// by, so a stale answer is dropped rather than applied.
  int _lookup = 0;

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

  /// What is missing before [canSave] opens. An untouched form says nothing: an
  /// empty form is not a mistake the customer has made yet.
  AddressSaveGap get saveGap {
    final noLine = _line.trim().isEmpty;
    final noPhone = _phone.trim().isEmpty;
    if (noLine && noPhone) return AddressSaveGap.none;
    if (!looksLikeAnAddress(_line)) return AddressSaveGap.line;
    if (noPhone) return AddressSaveGap.phone;
    return AddressSaveGap.none;
  }

  void setLine(String value) {
    if (value.trim().isNotEmpty) {
      _lineTyped = true;
      _cityOnly = false;
    }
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
  ///
  /// The point is set first and the line follows when it lands: the customer
  /// never waits on a geocoder, and a lookup that never answers costs them the
  /// typing they do today and nothing else.
  Future<void> setPin(LocationFix point) async {
    if (!point.isUsable) return;
    _locationMissing = false;
    _failureCode = null;
    if (_fix == point) return;
    _fix = point;
    _emit();
    await _autofill(point);
  }

  /// "Use my current location": asks the device once, on the customer's tap,
  /// and then asks what is at that point.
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
    if (fix != null && fix.isUsable) await _autofill(fix);
  }

  /// Fills the line from the cheapest source that knows one, and only the line.
  ///
  /// A reverse geocode can only name a street, and sometimes the area around
  /// it. It cannot supply the phone, the floor, the apartment, a landmark or a
  /// note - those are what the customer knows and the rider needs, and no
  /// later change should start filling them from a coordinate. A saved address
  /// is the customer's own knowledge and not a coordinate, but this still fills
  /// only the line: two addresses in one building can differ in the flat, and a
  /// wrong flat is worse than an empty one.
  ///
  /// Silent in every failure: nothing configured, provider down, nothing there
  /// to name, or a customer who has already typed.
  Future<void> _autofill(LocationFix point) async {
    if (_lineTyped) return;
    final lookup = ++_lookup;
    _cityOnly = false;
    final fill = await _filler.at(point);
    if (_disposed || _lineTyped) return;
    // a newer point was confirmed while this one was being looked up: its
    // answer is the only one that describes the pin the customer can see
    if (lookup != _lookup) return;
    final line = fill.line;
    if (line == null || line.isEmpty) {
      if (fill.cityOnly) {
        _cityOnly = true;
        _emit();
      }
      return;
    }
    _line = line;
    _filledLine = line;
    _proposed = line;
    _proposedAt = point;
    _emit();
  }

  /// The view has taken the fill into its text controller.
  void consumeFills() {
    if (_filledLine == null) return;
    _filledLine = null;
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
    await _keepCorrection();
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

  /// Keeps the customer's line for the spot a fill came from, when they wrote
  /// something other than what was proposed.
  ///
  /// Called on save, which is the moment their line is settled; on every
  /// keystroke it would store half-typed words.
  Future<void> _keepCorrection() async {
    final proposed = _proposed;
    final at = _proposedAt;
    if (proposed == null || at == null) return;
    final line = _line.trim();
    if (line.isEmpty || line == proposed) return;
    _proposed = null;
    _proposedAt = null;
    try {
      await _corrections.remember(at, line);
    } on Object {
      // a correction that cannot be kept costs one repeat, never an error
    }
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
