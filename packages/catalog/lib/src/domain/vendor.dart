/// Live status of a vendor on the home list (wireframe 1-home:
/// Open / Busy / Closed pill on each card).
enum VendorStatus { open, busy, closed }

/// Who delivers the vendor's orders: the vendor's own riders or the
/// Marketak fleet. Shown on the vendor info card (Ali 52401086).
enum DeliveryFleet { vendor, marketak }

/// A vendor shown on the home screen. Fixtures carry both names and a
/// pre-rendered hours line; the backend will send the same pairs plus
/// structured hours.
class Vendor {
  const Vendor({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.typeEn,
    required this.typeAr,
    required this.etaMinMinutes,
    required this.etaMaxMinutes,
    required this.deliveryFeePiasters,
    required this.status,
    required this.hoursLineEn,
    required this.hoursLineAr,
    required this.categoriesEn,
    required this.categoriesAr,
    required this.fleet,
    this.typeCode,
    this.opensAt,
    this.closesAt,
    this.closesSoon = false,
    this.recentOrders = 0,
    this.isNew = false,
    this.promoEn,
    this.promoAr,
    this.branchName,
    this.branchAddress,
    this.branchPhones = const [],
    this.latitude,
    this.longitude,
    this.distanceMeters,
    this.logoKey,
    this.coverKey,
  });

  final String id;
  final String nameEn;
  final String nameAr;

  /// Vendor type label (wireframe 1-home: "Restaurant", "Market",
  /// "Bakery") - its own bilingual field like the name.
  final String typeEn;
  final String typeAr;

  /// Backend type code (restaurant, market, ...); null on fixtures.
  final String? typeCode;

  /// When a closed vendor next opens, from the backend's hours. A card
  /// formats it itself; fixtures leave it null and use [hoursLineEn].
  final DateTime? opensAt;

  /// When an open shop closes, as Cairo wall-clock time (the server sends the
  /// same instant the vendor means, `closes_local`, 0365). Null for a closed
  /// shop - its card says when it opens instead.
  final DateTime? closesAt;

  /// The server's own answer to "is the shutter close enough to say so",
  /// computed from the `closing_soon_minutes` setting (0365). The card draws its
  /// minutes-left line on this and not on a threshold of its own, so the number
  /// lives in one place.
  final bool closesSoon;

  /// Whole minutes until this shop closes, from [now]; null when there is no
  /// closing time, and never negative - a clock that has run past the closing
  /// time reads zero rather than counting backwards.
  int? minutesUntilClose(DateTime now) {
    final closes = closesAt;
    if (closes == null) return null;
    final minutes = closes.difference(now).inMinutes;
    return minutes < 0 ? 0 : minutes;
  }

  final int etaMinMinutes;
  final int etaMaxMinutes;

  /// How long the kitchen needs to cook this order: the card read's
  /// `prep_time_min`, which the mapper carries in both ETA bounds (no address
  /// yet, so no travel allowance is invented). A shop whose read carried none
  /// answers zero, which is why the prep-versus-closing comparison treats zero
  /// as "nothing to say" rather than as a kitchen that needs no time.
  int get prepMinutes => etaMinMinutes;

  /// Integer piasters, never a float (the repo money rule). Format for
  /// display with AppNumberFormat.egpFromPiasters, never ad hoc.
  final int deliveryFeePiasters;

  final VendorStatus status;

  /// Display line such as "Open 9:00 AM - 11:00 PM" or "Opens 7:00 AM".
  /// Cards show it only for a closed vendor ("Opens 7:00 AM", tasks 5.5);
  /// an open card shows the Open pill and no hours (Ali 52401086, kept
  /// by Ali's deferral 56260539).
  final String hoursLineEn;
  final String hoursLineAr;

  /// What the vendor sells, shown as a category line on the info card
  /// (Ali 52401086's reference: "مسمط - مشويات - طواجن - وجبات").
  final List<String> categoriesEn;
  final List<String> categoriesAr;

  /// Who delivers this vendor's orders.
  final DeliveryFleet fleet;

  /// Discount label when the vendor has one (Ali 52402895: a promo
  /// pill like "خصم 10% على المنيو كله"); null when there is none.
  final String? promoEn;
  final String? promoAr;

  /// Orders in the last `popular_window_days` (30) from the customer's
  /// area; ranks "Popular near you" (Q-J). The backend sends the count.
  final int recentOrders;

  /// Recently joined; lists the vendor under "New vendors" (tasks 5.5).
  final bool isNew;

  /// The branch a pickup order collects from (0046): the same oldest active
  /// branch `place_order` picks, so the card and the order cannot disagree.
  /// Null on a vendor with no active branch, which therefore cannot take a
  /// pickup order.
  final String? branchName;

  /// Street and building of that branch, as the customer needs to arrive.
  final String? branchAddress;

  /// The branch's phone numbers, when it has them.
  final List<String> branchPhones;

  /// The branch's own point (vendor_branches.location, 0228). Null when the
  /// vendor has no active branch or its branch has no location - a vendor
  /// without a point cannot be a pin, and is left off the map rather than
  /// drawn somewhere wrong.
  final double? latitude;
  final double? longitude;

  /// Straight-line metres from the customer's point to the branch, when the
  /// caller asked with a point (0228). The home list asks with the point the
  /// address book gave, so it carries this too, and leaves it null when the
  /// customer has no point or theirs is outside the ground the app serves.
  final double? distanceMeters;

  /// Whether this vendor can be drawn as a pin at all.
  bool get hasPoint => latitude != null && longitude != null;

  /// vendors.logo_key: the logo the vendor uploaded from its dashboard, or null
  /// when it has none and the block draws the vendor type's glyph instead.
  final String? logoKey;

  /// vendors.cover_key: the wide picture behind the vendor page header, or null
  /// when the page draws the placeholder there.
  final String? coverKey;

  /// True when the customer can collect from this vendor.
  bool get hasBranch => (branchName ?? '').isNotEmpty;

  /// A home kitchen (0342): her food is delivered, and her place is hers
  /// (0343). The cart offers no pickup for her and the help row has no number
  /// of hers to call.
  bool get isHomeKitchen => typeCode == 'home_kitchen';

  /// Delivery estimate text: one number when both bounds match (no
  /// address yet: prep time only), a range otherwise.
  String get etaText => etaMinMinutes == etaMaxMinutes
      ? '$etaMinMinutes'
      : '$etaMinMinutes-$etaMaxMinutes';

  /// Closed vendors are dimmed and show their opening time (tasks 5.5).
  bool get isClosed => status == VendorStatus.closed;

  /// Name in the active locale.
  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;

  /// Type label in the active locale.
  String type(String languageCode) => languageCode == 'ar' ? typeAr : typeEn;

  /// True for a pharmacy, the one kind whose page carries a line about what the
  /// shop sells. The rule that line states - health products only, never a
  /// medicine - is Ali's (26 Dec 2026). The line itself is a builder pick of
  /// the same day, flagged for him and not yet his decision. The kind is data
  /// (`vendor_types`); this is the one place the app asks whether a vendor is a
  /// pharmacy, so the page and any later reader ask it here rather than
  /// comparing a code again.
  bool get isPharmacy => typeCode == 'pharmacy';

  /// Hours line in the active locale.
  String hoursLine(String languageCode) =>
      languageCode == 'ar' ? hoursLineAr : hoursLineEn;

  /// Category line in the active locale, joined with " - " like the
  /// agreed reference card.
  String categories(String languageCode) =>
      (languageCode == 'ar' ? categoriesAr : categoriesEn).join(' - ');

  /// How many tags a vendor card's single tag line shows.
  static const int cardTagCount = 3;

  /// Between the tags on that line ("Breakfast · Pastries"). Punctuation
  /// only, kept in one named place; both languages read it the same way.
  static const String tagSeparator = ' · ';

  /// The card's one tag line: at most [cardTagCount] tags, empty when the
  /// vendor has none.
  String tags(String languageCode) =>
      (languageCode == 'ar' ? categoriesAr : categoriesEn)
          .take(cardTagCount)
          .join(tagSeparator);

  /// True when the vendor delivers with its own riders, which is the only
  /// case a card says so (Ali 84150019, point 3).
  bool get hasOwnRiders => fleet == DeliveryFleet.vendor;

  /// Promo label in the active locale, null when the vendor has none.
  String? promo(String languageCode) =>
      languageCode == 'ar' ? promoAr : promoEn;
}
