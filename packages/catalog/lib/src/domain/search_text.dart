/// The same folding the database does (search_norm, 0078): lower case,
/// Arabic marks and tatweel dropped, alef variants to alef, alef maqsura
/// to ya, ta marbuta to ha. Used by the demo search so it behaves like the
/// real one.
String searchNorm(String text) {
  final buffer = StringBuffer();
  for (final unit in text.toLowerCase().runes) {
    if ((unit >= 0x064B && unit <= 0x065F) ||
        unit == 0x0670 ||
        unit == 0x0640) {
      continue;
    }
    buffer.writeCharCode(switch (unit) {
      0x0623 || 0x0625 || 0x0622 || 0x0671 => 0x0627,
      0x0649 => 0x064A,
      0x0629 => 0x0647,
      _ => unit,
    });
  }
  return buffer.toString();
}
