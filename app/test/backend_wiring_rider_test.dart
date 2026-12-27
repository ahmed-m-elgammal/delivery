import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/startup/backend_wiring.dart';

import 'support/backend_wiring_fixtures.dart';

void main() {
  test('rider constructor failure leaves customer repositories live', () async {
    final result = await wireBackend(
      prepare: backendWiringPlan,
      reportError: (error, stack, {required fatal}) async {},
    );
    final publishedServices = result.services!;
    var connectRan = false;
    var servicesSeenByRider = false;
    var dialerRead = false;
    final reports = <({Object error, bool fatal})>[];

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
      reportError: (error, stack, {required fatal}) async {
        reports.add((error: error, fatal: fatal));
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
    expect(reports, hasLength(1));
    expect(reports.single.error, isA<StateError>());
    expect(reports.single.fatal, isFalse);
  });

  test('dialer failure leaves customer repositories live', () async {
    final result = await wireBackend(
      prepare: backendWiringPlan,
      reportError: (error, stack, {required fatal}) async {},
    );
    final publishedServices = result.services!;
    var servicesSeenByRider = false;
    var dialerRead = false;
    final reports = <({Object error, bool fatal})>[];

    final dialer = await connectRiderAfterServices(
      services: publishedServices,
      connectRider: () {
        servicesSeenByRider = identical(publishedServices, result.services);
      },
      riderDialer: () async {
        dialerRead = true;
        throw StateError('dialer check failed');
      },
      reportError: (error, stack, {required fatal}) async {
        reports.add((error: error, fatal: fatal));
      },
    );

    expect(dialer, isNull);
    expect(servicesSeenByRider, isTrue);
    expect(dialerRead, isTrue);
    expect(publishedServices, same(result.services));
    expect(publishedServices.orders, same(result.services!.orders));
    expect(publishedServices.catalog, same(result.services!.catalog));
    expect(publishedServices.cart, same(result.services!.cart));
    expect(reports, hasLength(1));
    expect(reports.single.error, isA<StateError>());
    expect(reports.single.fatal, isFalse);
  });
}
