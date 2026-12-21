import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';
import 'package:promo/promo.dart';

import '../domain/checkout_policy.dart';
import 'cart_view_model.dart';

/// The cart's view model, built from the screen's own parameters.
///
/// A factory rather than a constructor call inside the screen: the list of
/// seams is the composition root's business, and the screen should read as one
/// line of setup. Nothing is decided here - every value is handed straight
/// through.
CartViewModel createCartViewModel({
  required CartRepository cartRepository,
  required PromoRepository promoRepository,
  required OrdersRepository ordersRepository,
  CatalogRepository? catalog,
  CartQuoteSource? quoteSource,
  AddressBook? addressBook,
  CheckoutPolicy policy = CheckoutPolicy.unknown,
  ({BalanceOrderPlacement? placement, Future<int?> Function()? read})? balance,
}) => CartViewModel(
  cartRepository: cartRepository,
  promoRepository: promoRepository,
  ordersRepository: ordersRepository,
  catalog: catalog,
  quoteSource: quoteSource,
  addressBook: addressBook,
  policy: policy,
  balance: balance?.placement,
  readBalance: balance?.read,
);
