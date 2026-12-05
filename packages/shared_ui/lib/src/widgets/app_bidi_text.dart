import 'package:material_ui/material_ui.dart';

/// Text whose direction comes from its own content, not from the app's locale.
///
/// The locale decides layout. It does not decide what an address says: in an
/// Arabic screen a Latin address such as `9 Road 233` otherwise resolves as
/// `Road 233 9`, because the Latin run and the leading digit become separate
/// bidi runs and the digit lands at the RTL end. On a Cairo street that is a
/// different address, so the base direction has to come from the text itself.
/// The web app does the same thing with `unicode-bidi: plaintext`.
///
/// Alignment still follows the app: an Arabic screen keeps the line against
/// its right edge even when the line itself reads left to right.
///
/// For free text whose script is unknown at build time (addresses, place
/// names). A value with a fixed direction, like a phone number, sets
/// [Text.textDirection] directly instead.
class AppBidiText extends StatelessWidget {
  const AppBidiText(this.text, {this.style, super.key});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final ambient = Directionality.of(context);
    return Text(
      text,
      style: style,
      textDirection: textDirectionFor(text),
      textAlign: ambient == TextDirection.rtl
          ? TextAlign.right
          : TextAlign.left,
    );
  }
}

/// The base direction of [text], from its first strong character (UAX #9 P2).
///
/// Digits, punctuation and spaces are skipped, since they carry no direction
/// of their own. Text with no letter at all reads left to right, so a bare
/// number keeps its digits in order.
TextDirection textDirectionFor(String text) {
  for (final rune in text.runes) {
    if (_isDigit(rune)) continue;
    if (_isRtlStrong(rune)) return TextDirection.rtl;
    if (_isLtrStrong(rune)) return TextDirection.ltr;
  }
  return TextDirection.ltr;
}

/// Wraps [value] in a left-to-right isolate (U+2066 ... U+2069), so a run with
/// its own direction, a phone number or a code, keeps its order inside a
/// right-to-left sentence. The marks are invisible, change no wording, and are
/// safe to carry in both languages.
String isolateLtr(String value) => '\u2066$value\u2069';

bool _isDigit(int rune) =>
    (rune >= 0x30 && rune <= 0x39) || // 0-9
    (rune >= 0x0660 && rune <= 0x0669) || // Arabic-Indic digits
    (rune >= 0x06F0 && rune <= 0x06F9); // Extended Arabic-Indic digits

bool _isRtlStrong(int rune) =>
    (rune >= 0x0590 && rune <= 0x08FF) || // Hebrew, Arabic, Syriac, Thaana, NKo
    (rune >= 0xFB1D && rune <= 0xFDFF) || // Hebrew and Arabic forms A
    (rune >= 0xFE70 && rune <= 0xFEFF); // Arabic forms B

bool _isLtrStrong(int rune) =>
    (rune >= 0x41 && rune <= 0x5A) || // A-Z
    (rune >= 0x61 && rune <= 0x7A) || // a-z
    ((rune >= 0xC0 && rune <= 0x24F) &&
        rune != 0xD7 &&
        rune != 0xF7) || // Latin-1 and Latin Extended, minus the maths signs
    (rune >= 0x370 && rune <= 0x4FF) || // Greek and Cyrillic
    (rune >= 0x531 && rune <= 0x58F); // Armenian
