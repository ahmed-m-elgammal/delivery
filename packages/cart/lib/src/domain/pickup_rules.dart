import 'package:catalog/catalog.dart';

/// Whether this bag can be collected instead of delivered (0045).
///
/// One branch, because a pickup point is one address; and never a home kitchen,
/// because collecting would print the street she cooks in - the rule 0342 and
/// 0343 exist to keep (Ali, 26 Dec: a customer sees her name, her photo and her
/// food, never her address).
///
/// It reads the bag, not the screen, so it lives beside the cart's other rules
/// rather than inside the view model that happens to hold the parts.
bool pickupAvailableFor(List<CartVendorPart> parts) =>
    parts.length <= 1 &&
    (parts.isEmpty ||
        (parts.first.vendor.hasBranch && !parts.first.vendor.isHomeKitchen));
