/// The last few words the customer searched, kept on this phone alone
/// (idea 10, 26 Dec 2026).
///
/// Device only, on purpose: nothing is sent to us, and the catalog owns no
/// server table for this and must not grow one - the words are a convenience
/// for the next visit, not a record of the customer. They live in the phone's
/// own preferences, so they go where the phone's backup goes: an Android backup
/// can carry them to a new phone, and clearing the app's data clears them.
abstract interface class RecentSearches {
  /// How many words are kept: four chips is what fits above the categories.
  static const int keep = 4;

  /// The words, newest first. Empty on a phone that has never searched.
  Future<List<String>> load();

  /// Adds [query] as the newest word and answers the list as it now stands.
  ///
  /// A longer search that continues an older word with a space or a hyphen
  /// replaces it - "shawarma", then "shawarma sandwich", is one search being
  /// narrowed - so a customer who types a phrase in pieces does not fill the
  /// list with its beginnings. A longer word that only starts with an older one
  /// ("pizza", then "pizzeria") is its own search and both are kept, so a stray
  /// prefix chip is possible; it is one tap to reuse, and that is better than
  /// dropping a search the customer actually made.
  Future<List<String>> record(String query);

  /// Forgets every word.
  Future<List<String>> clear();
}
