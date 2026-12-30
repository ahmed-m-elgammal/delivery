/// The words a customer-facing line may not use for a shop.
///
/// The app says **shop** in English and **المحل** in Arabic (Ali, 29 Dec 2026,
/// after the map's "5 shops are not on the map yet"). The code, the database
/// and the admin console say vendor, and that is fine: a customer never reads
/// any of them.
///
/// One list, imported by every guard that reads customer copy. Two lists is how
/// a "متجر" got into the catalog with the cart's guard green: the form a
/// translator picked was missing from the list the other package kept.
///
/// Every spelling a translator might reach for, singular and plural, with the
/// hamza forms. Guards match by substring, so المتاجر is caught by متاجر and
/// السوق by سوق. أسواق is listed on its own because سوق is not inside it:
/// أ س و ا ق never contains س و ق.
const shopWordsAr = <String>['متجر', 'متاجر', 'سوق', 'أسوق', 'أسواق'];

/// The same words as one pattern, for a guard that reads a whole file at once.
final RegExp shopWordAr = RegExp(shopWordsAr.join('|'));

/// The word the app does use for a shop, one and more than one. Kept beside
/// the list so a guard can prove it is not banning the word it wants.
const shopWordOkAr = <String>['محل', 'محلات'];
