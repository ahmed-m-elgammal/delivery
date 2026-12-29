import 'package:catalog/catalog.dart';

/// The one shop in this cart whose prep runs past its closing time, if any.
///
/// A cart can hold more than one shop, and a line per shop would stack up like
/// a warning list; the shop this order is furthest from making is the one
/// named, because that is the order most likely to be turned away. Nothing
/// here refuses anything (Ali, 29 Dec 2026): it decides only which numbers the
/// line prints.
PrepPastClose? prepPastCloseIn(List<CartVendorPart> parts, DateTime now) {
  PrepPastClose? worst;
  for (final part in parts) {
    final late = PrepPastClose.of(part.vendor, now);
    if (late == null) continue;
    if (worst == null || _overrun(late) > _overrun(worst)) worst = late;
  }
  return worst;
}

/// How far past the closing time this order runs: the minutes the kitchen is
/// short by.
int _overrun(PrepPastClose late) => late.prepMinutes - late.minutesLeft;
