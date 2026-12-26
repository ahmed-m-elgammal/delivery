/// The last few words the customer searched, kept on this phone alone
/// (idea 10, 26 Dec 2026).
///
/// Device only, on purpose: nothing is sent anywhere, no account holds it, and
/// a reinstall starts empty. The catalog owns no server table for this and must
/// not grow one - the words are a convenience for the next visit, not a record
/// of the customer.
abstract interface class RecentSearches {
  /// How many words are kept: four chips is what fits above the categories.
  static const int keep = 4;

  /// The words, newest first. Empty on a phone that has never searched.
  Future<List<String>> load();

  /// Adds [query] as the newest word and answers the list as it now stands.
  ///
  /// A word the customer is still typing replaces the shorter one it starts
  /// with, so one search typed a letter at a time is one entry, not four.
  Future<List<String>> record(String query);

  /// Forgets every word.
  Future<List<String>> clear();
}
