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
  AuthGateway? gateway,
  RestoredSession? restoredSession,
  BackendServices? services,
  Future<void> Function()? restoreCart,
  Future<ServiceArea?> Function()? serviceArea,
  Future<SupportContacts> Function()? supportContacts,
  Future<ReorderLimits> Function()? reorderLimits,
  Future<CheckoutPolicy> Function()? checkoutPolicy,
  Future<bool> Function()? riderSelfSignup,
}) => BackendWiringPlan(
  gateway: gateway ?? _AuthGateway(),
  restoredSession: restoredSession,
  services: services ?? _services(),
  restoreCart: restoreCart ?? () async {},
  readServiceArea: serviceArea ?? () async => null,
  readSupportContacts: supportContacts ??
      () async => const SupportContacts.none(),
  readReorderLimits: reorderLimits ?? () async => ReorderLimits.oneVendor,
  readCheckoutPolicy: checkoutPolicy ?? () async => CheckoutPolicy.unknown,
  readRiderSelfSignup: riderSelfSignup ?? () async => false,
);

void main() {
  test(
    'successful wiring returns the prepared services and read values',
    () async {
      final gateway = _AuthGateway();
      const restoredSession = RestoredSession(isGuest: true);
      final services = _services();
      const area = ServiceArea(
        city: {'en': 'Cairo'},
        governorate: {'en': 'Cairo'},
      );
      const contacts = SupportContacts('201025846123');
      const reorderLimits = ReorderLimits(multiVendor: true, maxVendors: 3);
      const checkoutPolicy = CheckoutPolicy(cancelWindowMinutes: 60);

      final result = await wireBackend(
        prepare: () => _plan(
          gateway: gateway,
          restoredSession: restoredSession,
          services: services,
          serviceArea: () async => area,
          supportContacts: () async => contacts,
          reorderLimits: () async => reorderLimits,
          checkoutPolicy: () async => checkoutPolicy,
          riderSelfSignup: () async => true,
        ),
        reportError: (error, stack, {required fatal}) async {},
      );

      expect(result.gateway, same(gateway));
      expect(result.restoredSession, same(restoredSession));
      expect(result.services, same(services));
      expect(result.serviceArea, same(area));
      expect(result.supportContacts, same(contacts));
      expect(result.reorderLimits, same(reorderLimits));
      expect(result.checkoutPolicy, same(checkoutPolicy));
      expect(result.riderSelfSignup, isTrue);
    },
  );

  test('runs the six backend reads in the reviewed order', () async {
    final order = <String>[];
    final result = await wireBackend(
      prepare: () => _plan(
        restoreCart: () async => order.add('restoreCart'),
        serviceArea: () async {
          order.add('serviceArea');
          return null;
        },
        supportContacts: () async {
          order.add('supportContacts');
          return const SupportContacts.none();
        },
        reorderLimits: () async {
          order.add('reorderLimits');
          return ReorderLimits.oneVendor;
        },
        checkoutPolicy: () async {
          order.add('checkoutPolicy');
          return CheckoutPolicy.unknown;
        },
        riderSelfSignup: () async {
          order.add('riderSelfSignup');
          return false;
        },
      ),
      reportError: (error, stack, {required fatal}) async {},
    );

    expect(result.services, isNotNull);
    expect(order, [
      'restoreCart',
      'serviceArea',
      'supportContacts',
      'reorderLimits',
      'checkoutPolicy',
      'riderSelfSignup',
    ]);
  });

  test('rider constructor failure leaves customer repositories live', () async {
    final result = await wireBackend(
      prepare: _plan,
      reportError: (error, stack, {required fatal}) async {},
    );
    final publishedServices = result.services!;
    var connectRan = false;
    var servicesSeenByRider = false;
    var dialerRead = false;

    final dialer = await connectRiderAfterServices(
      services: publishedServices,
      connectRider: () {
        connectRan = true;
        servicesSeenByRider = identical(publishedServices, result.services);
        throw StateError('rider initialization failed');
      },
      riderDialer: () async {
        dialerRead = true;
        return null;
      },
    );

    expect(dialer, isNull);
    expect(connectRan, isTrue);
    expect(servicesSeenByRider, isTrue);
    expect(dialerRead, isFalse);
    expect(publishedServices, same(result.services));
    expect(publishedServices.orders, same(result.services!.orders));
    expect(publishedServices.catalog, same(result.services!.catalog));
    expect(publishedServices.cart, same(result.services!.cart));
  });

  test('dialer failure leaves customer repositories live', () async {
    final result = await wireBackend(
      prepare: _plan,
      reportError: (error, stack, {required fatal}) async {},
    );
    final publishedServices = result.services!;
    var servicesSeenByRider = false;
    var dialerRead = false;

    final dialer = await connectRiderAfterServices(
      services: publishedServices,
      connectRider: () {
        servicesSeenByRider = identical(publishedServices, result.services);
      },
      riderDialer: () async {
        dialerRead = true;
        throw StateError('dialer check failed');
      },
    );

    expect(dialer, isNull);
    expect(servicesSeenByRider, isTrue);
    expect(dialerRead, isTrue);
    expect(publishedServices, same(result.services));
    expect(publishedServices.orders, same(result.services!.orders));
    expect(publishedServices.catalog, same(result.services!.catalog));
    expect(publishedServices.cart, same(result.services!.cart));
  });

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
