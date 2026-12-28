/// Fixtures the backend wiring tests share: a gateway that does nothing, a set
/// of reads a test can hold open, and the services and plan the wiring is built
/// from.
///
/// They live here rather than in one of the two test files so the wiring tests
/// and the rider tests build the same objects instead of two copies that drift
/// (AGENTS.md rule 4 is what forced the split at 416 lines).
library;

import 'dart:async';

import 'package:auth/auth.dart';
import 'package:cart/cart.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:help/help.dart';
import 'package:mobile/features/checkout/service_area.dart';
import 'package:mobile/features/startup/backend_wiring.dart';
import 'package:orders/orders_testing.dart';
import 'package:profile/profile_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:settings/settings_testing.dart';

class AuthGatewayStub implements AuthGateway {
  @override
  Future<void> continueAsGuest() async {}

  @override
  Future<void> signInWithApple() async {}

  @override
  Future<void> signInWithGoogle() async {}
}

class PendingBackendReads {
  final started = <String>[];
  int outstanding = 0;
  final cart = Completer<void>();
  final area = Completer<ServiceArea?>();
  final support = Completer<SupportContacts>();
  final reorder = Completer<ReorderLimits>();
  final checkout = Completer<CheckoutPolicy>();
  final riderSignup = Completer<bool>();

  Future<T> _pending<T>(String name, Completer<T> completer) {
    started.add(name);
    outstanding++;
    return completer.future.whenComplete(() {
      outstanding--;
    });
  }

  Future<void> restoreCart(DateTime until) => _pending('restoreCart', cart);

  Future<ServiceArea?> readServiceArea() => _pending('serviceArea', area);

  Future<SupportContacts> readSupportContacts() =>
      _pending('supportContacts', support);

  Future<ReorderLimits> readReorderLimits() =>
      _pending('reorderLimits', reorder);

  Future<CheckoutPolicy> readCheckoutPolicy() =>
      _pending('checkoutPolicy', checkout);

  Future<bool> readRiderSelfSignup() =>
      _pending('riderSelfSignup', riderSignup);

  void completeAll() {
    cart.complete();
    area.complete(const ServiceArea(
      city: {'en': 'Cairo'},
      governorate: {'en': 'Cairo'},
    ));
    support.complete(const SupportContacts('201025846123'));
    reorder.complete(const ReorderLimits(multiVendor: true, maxVendors: 3));
    checkout.complete(const CheckoutPolicy(cancelWindowMinutes: 60));
    riderSignup.complete(true);
  }
}

BackendServices backendServices() => BackendServices(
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

BackendWiringPlan backendWiringPlan({
  AuthGateway? gateway,
  RestoredSession? restoredSession,
  BackendServices? services,
  Future<void> Function(DateTime until)? restoreCart,
  Future<ServiceArea?> Function()? serviceArea,
  Future<SupportContacts> Function()? supportContacts,
  Future<ReorderLimits> Function()? reorderLimits,
  Future<CheckoutPolicy> Function()? checkoutPolicy,
  Future<bool> Function()? riderSelfSignup,
}) => BackendWiringPlan(
  gateway: gateway ?? AuthGatewayStub(),
  restoredSession: restoredSession,
  services: services ?? backendServices(),
  restoreCart: restoreCart ?? (until) async {},
  readServiceArea: serviceArea ?? () async => null,
  readSupportContacts: supportContacts ??
      () async => const SupportContacts.none(),
  readReorderLimits: reorderLimits ?? () async => ReorderLimits.oneVendor,
  readCheckoutPolicy: checkoutPolicy ?? () async => CheckoutPolicy.unknown,
  readRiderSelfSignup: riderSelfSignup ?? () async => false,
);
