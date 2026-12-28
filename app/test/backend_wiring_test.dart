import 'package:auth/auth.dart';
import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:help/help.dart';
import 'package:mobile/features/checkout/service_area.dart';
import 'package:mobile/features/startup/backend_wiring.dart';

import 'support/backend_wiring_fixtures.dart';

void main() {
  test(
    'successful wiring returns the prepared services and read values',
    () async {
      final gateway = AuthGatewayStub();
      const restoredSession = RestoredSession(isGuest: true);
      final services = backendServices();
      const area = ServiceArea(
        city: {'en': 'Cairo'},
        governorate: {'en': 'Cairo'},
      );
      const contacts = SupportContacts('201025846123');
      const reorderLimits = ReorderLimits(multiVendor: true, maxVendors: 3);
      const checkoutPolicy = CheckoutPolicy(cancelWindowMinutes: 60);

      final result = await wireBackend(
        prepare: () => backendWiringPlan(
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
      prepare: () => backendWiringPlan(
        restoreCart: (until) async => order.add('restoreCart'),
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

  test('starts all six reads before any one completes', () async {
    final reads = PendingBackendReads();
    final resultFuture = wireBackend(
      prepare: () => backendWiringPlan(
        restoreCart: reads.restoreCart,
        serviceArea: reads.readServiceArea,
        supportContacts: reads.readSupportContacts,
        reorderLimits: reads.readReorderLimits,
        checkoutPolicy: reads.readCheckoutPolicy,
        riderSelfSignup: reads.readRiderSelfSignup,
      ),
      reportError: (error, stack, {required fatal}) async {},
    );

    await Future<void>.delayed(Duration.zero);
    final startedBeforeCompletion = List<String>.from(reads.started);
    final outstandingBeforeCompletion = reads.outstanding;
    reads.completeAll();
    final result = await resultFuture;

    expect(startedBeforeCompletion, [
      'restoreCart',
      'serviceArea',
      'supportContacts',
      'reorderLimits',
      'checkoutPolicy',
      'riderSelfSignup',
    ]);
    expect(outstandingBeforeCompletion, 6);
    expect(result.services, isNotNull);
    expect(result.riderSelfSignup, isTrue);
  });

  testWidgets(
    'the settings cap preserves ready values and discards late values',
    (tester) async {
      final reads = PendingBackendReads();
      final services = backendServices();
      var wiringCompleted = false;
      final resultFuture = wireBackend(
        prepare: () => backendWiringPlan(
          services: services,
          restoreCart: reads.restoreCart,
          serviceArea: reads.readServiceArea,
          supportContacts: reads.readSupportContacts,
          reorderLimits: reads.readReorderLimits,
          checkoutPolicy: reads.readCheckoutPolicy,
          riderSelfSignup: reads.readRiderSelfSignup,
        ),
        reportError: (error, stack, {required fatal}) async {},
        // Simulate two seconds already spent in this group; the cap should
        // therefore fire after the remaining six seconds of fake time.
        elapsedClock: () => const Duration(seconds: 2),
      ).then((result) {
        wiringCompleted = true;
        return result;
      });

      await tester.pump();
      expect(reads.outstanding, 6);
      const area = ServiceArea(
        city: {'en': 'Cairo'},
        governorate: {'en': 'Cairo'},
      );
      const contacts = SupportContacts('201025846123');
      reads.area.complete(area);
      reads.support.complete(contacts);
      await tester.pump();

      await tester.pump(
        AppDuration.backendRequest - const Duration(seconds: 2),
      );
      expect(wiringCompleted, isFalse);

      // The cart is still being restored, so wiring waits even though the
      // five settings have reached their cap.
      reads.cart.complete();
      reads.reorder.complete(
        const ReorderLimits(multiVendor: true, maxVendors: 3),
      );
      reads.checkout.complete(const CheckoutPolicy(cancelWindowMinutes: 60));
      reads.riderSignup.complete(true);
      final result = await resultFuture;

      expect(wiringCompleted, isTrue);
      expect(result.services, same(services));
      expect(result.serviceArea, same(area));
      expect(result.supportContacts, same(contacts));
      expect(result.reorderLimits.vendorLimit, 1);
      expect(result.checkoutPolicy.cancelWindowMinutes, isNull);
      expect(result.riderSelfSignup, isFalse);

      await tester.pump();
      expect(result.services, same(services));
      expect(result.serviceArea, same(area));
      expect(result.supportContacts, same(contacts));
      expect(result.reorderLimits.vendorLimit, 1);
      expect(result.checkoutPolicy.cancelWindowMinutes, isNull);
      expect(result.riderSelfSignup, isFalse);
    },
  );

  test('wiring failure reports nonfatal and returns unavailable', () async {
    final reports = <({Object error, bool fatal})>[];
    final result = await wireBackend(
      prepare: () => backendWiringPlan(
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
