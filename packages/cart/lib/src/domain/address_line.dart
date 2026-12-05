/// Whether a typed address line can be an address at all.
///
/// The same rule the database holds in `addresses_line_is_an_address`
/// (migration 0086): at most 200 characters and at least one letter once
/// trimmed. `25-` is refused; `ش 9`, `بيت 4` and `Villa 7` are kept.
///
/// It stops what cannot be an address, not a well-formed wrong one: a correct
/// looking line for the wrong building passes here and always will. Kept as a
/// plain function so the form and its test agree without a widget.
bool looksLikeAnAddress(String line) {
  final trimmed = line.trim();
  if (trimmed.isEmpty || trimmed.length > 200) return false;
  // what is left once digits, punctuation, symbols and spaces are gone: one
  // character of any script is enough, which is what keeps `ش 9` a real
  // address while `25-` is not. `\p{N}` covers the Arabic-Indic digits too,
  // which the database has to name by hand (`٢٥` must not pass). Stricter
  // than the table on purpose: a line of symbols only is refused here and
  // allowed there, so the button stays off rather than the save failing.
  return RegExp(r'[^\s\p{P}\p{N}\p{S}]', unicode: true).hasMatch(trimmed);
}
