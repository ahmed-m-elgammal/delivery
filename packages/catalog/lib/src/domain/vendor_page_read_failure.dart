/// Which read on the shop page failed, and the error behind it.
///
/// The page makes five reads: the card, the types, the menu (its categories
/// and items) and two extras, the branch and the hours. The card and the menu
/// are the page - without them there is nothing to draw, so their failure is
/// the page's failure. The extras are not: a shop whose hours read failed still
/// has a menu to order from, and taking the whole page down for them is how a
/// slow link turns into "couldn't load" on every shop.
///
/// This type exists so the failure can say which read it was. A bare
/// `StateError` or a swallowed exception left the error screen showing one
/// sentence for every possible cause, which is the state Ali's phone was stuck
/// in on 27 Dec: every shop, the same sentence, nothing to act on.
class VendorPageReadFailure implements Exception {
  const VendorPageReadFailure(this.read, this.cause);

  /// 'card' or 'menu': the reads the page cannot do without.
  final String read;

  /// What actually went wrong, kept rather than dropped.
  final Object cause;

  @override
  String toString() => 'VendorPageReadFailure($read): $cause';
}
