import 'home_data.dart';
import 'search_text.dart';
import 'vendor.dart';

/// A localized catalogue category and the shops that actually list it.
/// These are vendor-owned labels, not app copy or guessed search terms.
class SearchCategory {
  const SearchCategory._(this.key, this.label, this.vendors);

  final String key;
  final String label;
  final List<Vendor> vendors;

  static List<SearchCategory> fromVendors(
    List<Vendor> vendors,
    String languageCode, {
    required bool openOnly,
  }) {
    final groups = <String, (String, List<Vendor>)>{};
    for (final vendor in HomeData.openFirst(vendors)) {
      if (openOnly && vendor.isClosed) continue;
      final labels = languageCode == 'ar'
          ? vendor.categoriesAr
          : vendor.categoriesEn;
      final seen = <String>{};
      for (final value in labels) {
        final label = value.trim();
        final key = searchNorm(label);
        if (key.isEmpty || !seen.add(key)) continue;
        final group = groups.putIfAbsent(key, () => (label, <Vendor>[]));
        group.$2.add(vendor);
      }
    }
    return [
      for (final MapEntry(key: key, value: (label, vendors)) in groups.entries)
        SearchCategory._(key, label, List.unmodifiable(vendors)),
    ];
  }
}
