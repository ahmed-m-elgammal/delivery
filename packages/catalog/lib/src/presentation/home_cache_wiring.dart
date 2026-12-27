import 'package:location/location.dart';
import 'package:orders/orders.dart';

import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/home_cache.dart';
import 'home_view_model.dart';

/// Inputs needed to create the home view model, including its offline cache.
abstract interface class HomeCacheWiringSource {
  /// The repository that supplies fresh home data.
  CatalogRepository? get repository;

  /// The saved address line, when the composition root has one.
  Future<String?> Function()? get addressLoader;

  /// Opens the address picker owned by the composition root.
  Future<String?> Function()? get addressPicker;

  /// The default address point, when the composition root has one.
  Future<LocationFix?> Function()? get addressPointLoader;

  /// Where the last home read is kept, so a phone with no signal still shows
  /// the shops it saw this morning, with their age on screen (idea 11). Null
  /// leaves the offline screen as it was: an error and a retry.
  HomeCache? get cache;
}

/// Creates the view model with the home screen's cache and address wiring.
///
/// [cart] and [orders] come from the screen's own state rather than from the
/// widget: the home's order cards read the orders once, through the same view
/// model the Orders tab uses, so the two cannot disagree.
HomeViewModel homeCacheWiring(
  HomeCacheWiringSource source, {
  CartRepository? cart,
  OrdersViewModel? orders,
}) => HomeViewModel(
  repository: source.repository!,
  cart: cart,
  orders: orders,
  addressLoader: source.addressLoader,
  addressPicker: source.addressPicker,
  addressPointLoader: source.addressPointLoader,
  cache: source.cache,
);
