import 'package:auth/auth.dart';
import 'package:cart/cart.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:help/help.dart';
import 'package:mobile/features/checkout/service_area.dart';
import 'package:mobile/features/startup/backend_wiring.dart';
import 'package:orders/orders_testing.dart';
import 'package:profile/profile_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:settings/settings_testing.dart';

class _AuthGateway implements AuthGateway {
  @override
  Future<void> continueAsGuest() async {}

  @override
  Future<void> signInWithApple() async {}

  @override
  Future<void> signInWithGoogle() async {}
}

BackendServices _services() => BackendServices(
  orders: InMemoryOrdersRepository(),
  orderPlacement: null,
  catalog: const FakeCatalogRepository(),
  itemPricing: null,
  dishSearch: const FakeDishSearchRepository(),
  cart: InMemoryCartRepository(),
  promo: const FakePromoRepository(),
  offerPopup: null,
  push: null,
  settings: InMemorySettingsRepository(),
  addresses: InMemoryAddressRepository(),
);

BackendWiringPlan _plan({
  Future<ServiceArea?> Function()? serviceArea,
}) => BackendWiringPlan(
  gateway: _AuthGateway(),
  restoredSession: null,
  services: _services(),
  restoreCart: () async {},
  readServiceArea: serviceArea ?? () async => null,
  readSupportContacts: () async => const SupportContacts.none(),
  readReorderLimits: () async => ReorderLimits.oneVendor,
  readCheckoutPolicy: () async => CheckoutPolicy.unknown,
  readRiderSelfSignup: () async => false,
  connectRider: () {},
  riderDialer: () async => null,
);

void main() {
  test('wiring failure reports nonfatal and returns unavailable', () async {
    final reports = <({Object error, bool fatal})>[];
    final result = await wireBackend(
      prepare: () => _plan(
        serviceArea: () async => throw StateError('read contract failed'),
      ),
      reportError: (error, stack, {required fatal}) async {
        reports.add((error: error, fatal: fatal));
      },
    );

    expect(result.gateway, isA<UnavailableAuthGateway>());
    expect(result.restoredSession, isNull);
    expect(result.services, isNull);
    expect(result.serviceArea, isNull);
    expect(result.supportContacts.isConfigured, isFalse);
    expect(result.reorderLimits.vendorLimit, 1);
    expect(result.checkoutPolicy.cancelWindowMinutes, isNull);
    expect(result.riderSelfSignup, isFalse);
    expect(reports, hasLength(1));
    expect(reports.single.error, isA<StateError>());
    expect(reports.single.fatal, isFalse);
  });

  test('a failure while the services are built is guarded too', () async {
    final reports = <({Object error, bool fatal})>[];
    final result = await wireBackend(
      // the live one: FirebasePushGateway reads FirebaseMessaging.instance, which
      // throws FirebaseException when Firebase never started
      prepare: () => throw FirebaseException(
        plugin: 'core',
        code: 'no-app',
        message: "No Firebase App '[DEFAULT]' has been created",
      ),
      reportError: (error, stack, {required fatal}) async {
        reports.add((error: error, fatal: fatal));
      },
    );

    expect(result.gateway, isA<UnavailableAuthGateway>());
    expect(result.services, isNull);
    expect(result.restoredSession, isNull);
    expect(reports, hasLength(1));
    expect(reports.single.error, isA<FirebaseException>());
    expect(reports.single.fatal, isFalse);
  });
}
