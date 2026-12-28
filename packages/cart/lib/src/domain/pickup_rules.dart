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

/// Whether the customer app offers pickup at all.
///
/// Ali, 28 Dec: pickup is hidden from the customer side, not removed. The
/// branch stays in the schema, in the quote, in the placement and in the
/// tracking - a pickup order placed before this is still a real order - but the
/// customer can no longer choose it, so nothing downstream of the choice can be
/// reached from the app. The chips, the branch card, the "cash at the branch"
/// copy and the pickup tracking labels are all still here and still tested
/// through the view model; only the way in is closed.
///
/// Flip this to true to bring the choice back: it is the one switch.
const bool customerPickupOffered = false;
