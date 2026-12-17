/// Copy that came out of a row we wrote ourselves, made safe to show.
///
/// Some of our own text lives in the same fields a vendor fills. The seed rows
/// carry "seed location, not a verified storefront" inside the address, and a
/// note like that is written for us, not for the person ordering lunch. It is
/// dropped here, at the one edge where stored data becomes copy, so no screen
/// has to know which notes exist and no screen can print one.
library;

/// The notes we write to ourselves. A bracketed phrase carrying one of these
/// is not part of the address or the name it was typed beside, and neither is
/// a trailing note after a separator.
const internalNoteMarkers = <String>[
  'seed location',
  'not a verified storefront',
  'placeholder',
  'todo',
  'fixme',
  'debug',
  'lorem ipsum',
];

/// [raw] with our own notes taken out, tidied, and readable.
///
/// Empty when the whole value was a note: the caller then has nothing true to
/// show, and says so in its own words or leaves the line out.
String customerText(String raw) {
  var text = _withoutBracketedNotes(raw);
  text = _cutAtBareNote(text);
  return _tidy(text);
}

final _bracketed = RegExp(r'\(([^)]*)\)');

String _withoutBracketedNotes(String raw) {
  return raw.replaceAllMapped(_bracketed, (match) {
    final inner = match.group(1)?.toLowerCase() ?? '';
    return _hasNote(inner) ? ' ' : match.group(0)!;
  });
}

/// A note that was typed without brackets, e.g. "Maadi, Cairo - seed location":
/// everything from the note on belongs to us, so it goes.
String _cutAtBareNote(String text) {
  final lower = text.toLowerCase();
  var cut = -1;
  for (final marker in internalNoteMarkers) {
    final at = lower.indexOf(marker);
    if (at < 0) continue;
    if (cut < 0 || at < cut) cut = at;
  }
  if (cut < 0) return text;
  return text.substring(0, cut);
}

bool _hasNote(String lower) {
  for (final marker in internalNoteMarkers) {
    if (lower.contains(marker)) return true;
  }
  return false;
}

/// Whitespace collapsed, and the separators a cut leaves behind taken off the
/// end: "Heliopolis, Cairo ," reads as "Heliopolis, Cairo".
String _tidy(String raw) {
  var text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  const separators = ' ,;:-\u00b7\u060c\u061b';
  while (text.isNotEmpty && separators.contains(text[text.length - 1])) {
    text = text.substring(0, text.length - 1).trimRight();
  }
  return text;
}
