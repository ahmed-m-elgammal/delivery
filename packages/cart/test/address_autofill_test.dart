import 'dart:async';

import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// The address fills itself from where the customer is, and only with what a
/// coordinate can know: the street, and maybe the area. Never the phone, the
/// floor, the apartment, a landmark or a note - those are the customer's, and
/// the point of these tests is that a later change cannot start inventing them.
class _Fix implements LocationService {
  _Fix(this.point);

  final LocationFix? point;

  @override
  Future<LocationFix?> currentFix() async => point;

  @override
  Future<LocationFix?> lastKnownFix() async => point;
}

class _Placement implements OrderPlacement {
  final List<Map<String, Object?>> saved = [];

  @override
  Future<CustomerAddress> addAddress({
    required String line,
    required String phone,
    double? latitude,
    double? longitude,
    String? label,
    String? floor,
    String? apartment,
    String? landmark,
    String? note,
  }) async {
    saved.add({
      'line': line,
      'phone': phone,
      'latitude': latitude,
      'longitude': longitude,
      'label': label,
      'floor': floor,
      'apartment': apartment,
      'landmark': landmark,
      'note': note,
    });
    return CustomerAddress(id: 'a1', line: line, phone: phone);
  }

  @override
  Future<CustomerAddress?> defaultAddress() async => null;

  @override
  Future<ProfileStatus> profileStatus() async => const ProfileStatus(
    name: true,
    phone: true,
    address: false,
    complete: false,
  );

  @override
  Future<ProfileStatus> saveProfile({String? name, String? phone}) async =>
      profileStatus();

  @override
  Future<String> placeOrder(PlaceOrderRequest request) async => 'order-1';

  @override
  Future<void> cancelOrder(String orderId, {String reason = ''}) async {}
}

class _Geocoder implements ReverseGeocoder {
  _Geocoder(this.place, {this.failure});

  final GeocodedPlace? place;
  final Object? failure;
  int asked = 0;
  Completer<void>? gate;
  String? lastLanguage;

  @override
  Future<GeocodedPlace?> at(LocationFix point, {required String language}) async {
    asked++;
    lastLanguage = language;
    if (gate != null) await gate!.future;
    if (failure != null) throw failure!;
    return place;
  }
}

const _arish = LocationFix(latitude: 31.1316, longitude: 33.8033);

void main() {
  setUpAll(loadBrandFonts);

  AddressViewModel viewModel(_Geocoder geocoder, {LocationFix? fix = _arish}) =>
      AddressViewModel(
        _Placement(),
        _Fix(fix),
        geocoder: geocoder,
      );

  test('the street fills in, and nothing else does', () async {
    final geocoder = _Geocoder(
      const GeocodedPlace(
        road: 'شارع الساحه',
        houseNumber: '12',
        area: 'الساحة',
      ),
    );
    final vm = viewModel(geocoder);

    await vm.useMyLocation(language: 'ar');

    expect(vm.line, '12 شارع الساحه');
    expect(vm.filledLine, '12 شارع الساحه');
    expect(vm.label, 'الساحة', reason: 'the area is what the label is for');
    expect(vm.phone, isEmpty);
    expect(vm.floor, isEmpty);
    expect(vm.apartment, isEmpty);
    expect(vm.landmark, isEmpty);
    expect(vm.note, isEmpty);
    expect(vm.fix, _arish, reason: 'the point is still the point');
    expect(geocoder.lastLanguage, 'ar', reason: 'asked in the screen language');
  });

  test('a line the customer typed is never overwritten', () async {
    final geocoder = _Geocoder(const GeocodedPlace(road: 'شارع اسيوط'));
    final vm = viewModel(geocoder);

    vm.setLine('بيت 4');
    await vm.useMyLocation(language: 'ar');

    expect(vm.line, 'بيت 4');
    expect(vm.filledLine, isNull);
    expect(geocoder.asked, 0, reason: 'no point asking a question already answered');
  });

  test('typing while the geocode is in flight wins', () async {
    final geocoder = _Geocoder(const GeocodedPlace(road: 'شارع اسيوط'))
      ..gate = Completer<void>();
    final vm = viewModel(geocoder);

    final pending = vm.useMyLocation(language: 'ar');
    vm.setLine('بيت 4');
    geocoder.gate!.complete();
    await pending;

    expect(vm.line, 'بيت 4');
    expect(vm.filledLine, isNull);
  });

  test('a label the customer typed is kept', () async {
    final geocoder = _Geocoder(
      const GeocodedPlace(road: 'شارع الساحه', area: 'الساحة'),
    );
    final vm = viewModel(geocoder);

    vm.setLabel('البيت');
    await vm.useMyLocation(language: 'ar');

    expect(vm.label, 'البيت');
    expect(vm.filledLabel, isNull);
    expect(vm.line, 'شارع الساحه');
  });

  test('a city with no street fills nothing and still saves the point', () async {
    // the common answer in Arish: the town, no street named
    final geocoder = _Geocoder(const GeocodedPlace(city: 'Arish'));
    final vm = viewModel(geocoder);

    await vm.useMyLocation(language: 'ar');

    expect(vm.line, isEmpty, reason: 'a city is not a street');
    expect(vm.filledLine, isNull);
    expect(vm.fix, _arish, reason: 'the point is saved even with no street');
    expect(vm.canSave, isFalse, reason: 'the customer still types the street');
  });

  test('a geocoder that fails changes nothing and shows nothing', () async {
    final geocoder = _Geocoder(null, failure: StateError('down'));
    final vm = viewModel(geocoder);

    await vm.useMyLocation(language: 'en');

    expect(vm.line, isEmpty);
    expect(vm.filledLine, isNull);
    expect(vm.failureCode, isNull, reason: 'no error reaches the form');
    expect(vm.fix, _arish);
  });

  test('no device fix means no geocode is asked for', () async {
    final geocoder = _Geocoder(const GeocodedPlace(road: 'شارع اسيوط'));
    final vm = viewModel(geocoder, fix: null);

    await vm.useMyLocation(language: 'en');

    expect(vm.locationMissing, isTrue);
    expect(geocoder.asked, 0);
    expect(vm.line, isEmpty);
  });

  test('a pin from the map fills the street too', () async {
    final geocoder = _Geocoder(const GeocodedPlace(road: 'شارع 23 يوليو'));
    final vm = viewModel(geocoder);

    await vm.setPin(const LocationFix(latitude: 31.14, longitude: 33.79),
        language: 'ar');

    expect(vm.line, 'شارع 23 يوليو');
    expect(vm.fix?.latitude, 31.14);
  });

  testWidgets('the form shows the filled street in the field', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final geocoder = _Geocoder(
      const GeocodedPlace(road: 'شارع الساحه', area: 'الساحة'),
    );
    final vm = viewModel(geocoder);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: AddressScreen(
          placement: _Placement(),
          locationService: _Fix(_arish),
          viewModel: vm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();

    expect(find.text('شارع الساحه'), findsOneWidget);
    expect(find.text('الساحة'), findsOneWidget);
  });
}
