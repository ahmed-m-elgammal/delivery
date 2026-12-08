import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/l10n/location_localizations.dart';

/// The credit is a licence notice, not UI copy: the wording is fixed by the
/// Open Database License, so it is pinned here rather than left to a translator
/// edit, and the Arabic one keeps the Latin name in its own run so the bidi
/// algorithm cannot reorder it.
void main() {
  test('the credit reads as the licence requires, in both languages', () async {
    final en = await LocationLocalizations.delegate.load(const Locale('en'));
    final ar = await LocationLocalizations.delegate.load(const Locale('ar'));
    expect(en.mapAttribution, '© OpenStreetMap contributors');
    expect(ar.mapAttribution, contains('\u2068OpenStreetMap\u2069'));
    expect(ar.mapAttribution, startsWith('©'));
  });
}
