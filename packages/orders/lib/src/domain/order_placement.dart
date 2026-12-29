/// Placing and cancelling an order through the backend (0035, 0036).
///
/// The client sends WHAT it wants, never a price: variant ids, quantities and
/// notes. Every number is computed server-side (`place_order`), so nothing here
/// carries money except for display.
library;

/// How the customer gets the order: delivered to their address, or collected
/// from the vendor's branch (rules-v1 section 9, 0045). The wire value is what
/// `place_order`'s `p_fulfilment` takes.
enum Fulfilment {
  delivery('delivery'),
  pickup('pickup');

  const Fulfilment(this.wire);

  /// The value the backend reads; never shown to the customer.
  final String wire;
}

/// One line of the order: what the customer picked, which choices they made,
/// and how many.
class OrderLine {
  const OrderLine({
    required this.variantId,
    required this.quantity,
    this.note = '',
    this.optionIds = const [],
    this.weightOptionId,
  });

  /// The item variant id. The catalog's product id IS the variant id, which is
  /// what an order line points at.
  final String variantId;
  final int quantity;

  /// The customer's words for this line; empty when they left it blank.
  final String note;

  /// The choices made for this line (flow 1.4). The server prices them: the app
  /// sends which options, never what they cost. Empty for a plain line, and an
  /// old payload without the key is a plain line to the server.
  final List<String> optionIds;

  /// The amount a weighed line is for: one of the shop's weight_options rows
  /// (0369). The server reads the grams and the kilo price from that row, so a
  /// phone never sends either. Null on a plain line.
  final String? weightOptionId;

  Map<String, dynamic> toJson() => {
    'variant_id': variantId,
    'quantity': quantity,
    if (note.trim().isNotEmpty) 'note': note.trim(),
    if (optionIds.isNotEmpty) 'options': optionIds,
    if (weightOptionId != null) 'weight_option_id': weightOptionId,
  };
}

/// What checkout asks the server to create.
class PlaceOrderRequest {
  const PlaceOrderRequest({
    required this.lines,
    this.promoCode,
    this.fulfilment = Fulfilment.delivery,
    this.idempotencyKey,
    this.addressId,
    this.note,
    this.scheduledFor,
    this.expectedTotalPiasters,
  });

  final List<OrderLine> lines;

  /// The total checkout showed the customer, in integer piasters, sent so the
  /// server can hold that number (0366). `place_order` compares it with its own
  /// total in the same transaction that prices the order and refuses with
  /// `place_order:total_moved` when they differ, which is the one check a
  /// stale cart cannot slip past. Null means no expectation: the server prices
  /// and charges, and the customer's number was never promised.
  final int? expectedTotalPiasters;

  /// The customer's words for the whole order (0232 `orders.note`), never a
  /// line's own note. Null or blank is the normal case.
  final String? note;

  /// The address this order is delivered to, as the customer picked it at
  /// checkout. Null means the customer's default address, which is what a
  /// build with no picker sends; a pickup order has no address at all.
  final String? addressId;

  /// The slot the customer chose for a scheduled order (0345), or null for an
  /// order placed for now. The server owns the floor and the release clock.
  final DateTime? scheduledFor;

  /// A code the customer typed; the server decides whether it applies.
  final String? promoCode;

  /// Delivered or collected (0045). A pickup order carries no address and no
  /// delivery fee, so the server is told which one it is up front.
  final Fulfilment fulfilment;

  /// One key per checkout attempt (0108): a retry carrying the same key is
  /// answered with the order it already placed.
  final String? idempotencyKey;
}

/// The customer's stored address, as checkout shows it. The location is
/// server-side only: the app never needs the point, and there is no pin-drop
/// map in v1.
class CustomerAddress {
  const CustomerAddress({
    required this.id,
    required this.line,
    required this.phone,
    this.label,
    this.isDefault = false,
    this.floor,
    this.apartment,
    this.landmark,
    this.note,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String line;
  final String phone;

  /// The four parts of the door a street line cannot hold (0156): the floor,
  /// the flat, the building beside it and what the customer wants the rider to
  /// know. Every one is optional and null is the normal case.
  final String? floor;
  final String? apartment;
  final String? landmark;
  final String? note;

  /// The customer's own name for the place (Home, Work); null when they left
  /// it blank. Their words, never UI copy.
  final String? label;

  /// True for the address the server sends an order to when checkout does not
  /// name one.
  final bool isDefault;

  /// The address's own point, read from the generated columns in 0230.
  ///
  /// This is what lets the address form recognise a door it already knows: a
  /// pin that lands within a few metres of a saved address fills from that
  /// address instead of asking a geocoder anything. Null on an address saved
  /// without a point (0175), and null means "no point", never zero - zero is a
  /// real coordinate in the Gulf of Guinea.
  final double? latitude;
  final double? longitude;

  /// Whether this address has a point to be matched against.
  bool get hasPoint => latitude != null && longitude != null;
}

/// What the customer's profile is missing (0039 `profile_status`). One answer
/// for the whole gate, so the screen renders only the empty fields instead of
/// discovering gaps one refusal at a time.
class ProfileStatus {
  const ProfileStatus({
    required this.name,
    required this.phone,
    required this.address,
    required this.complete,
    this.nameValue,
    this.phoneValue,
  });

  /// The backend's jsonb answer. Missing keys read as "not there", which is
  /// what the gate should assume.
  factory ProfileStatus.fromJson(Map<String, dynamic> json) => ProfileStatus(
    name: json['name'] == true,
    phone: json['phone'] == true,
    address: json['address'] == true,
    complete: json['complete'] == true,
    nameValue: json['name_value'] as String?,
    phoneValue: json['phone_value'] as String?,
  );

  final bool name;
  final bool phone;
  final bool address;
  final bool complete;

  /// The customer's own values, so the gate prefills what exists and reuses the
  /// phone for the address instead of asking for the same number twice.
  final String? nameValue;
  final String? phoneValue;

  bool get needsName => !name;
  bool get needsPhone => !phone;
  bool get needsAddress => !address;

  /// Nothing to ask for: the gate closes itself.
  bool get nothingMissing => name && phone && address;
}

/// A placement or cancel the server refused, carrying the backend's own code
/// (`place_order:<code>` / `cancel_order:<code>`), never server prose. The
/// presentation maps the code to a localized line.
class OrderFailure implements Exception {
  const OrderFailure(this.code, {this.serverTotalPiasters});

  /// For example `place_order:vendor_closed`, or [noAddress].
  final String code;

  /// The server's own total when the refusal carries one (0366 sends it in the
  /// error's detail), so the screen can say the new number instead of asking
  /// the customer to guess. Null on every other refusal.
  final int? serverTotalPiasters;

  /// The order was priced differently from the total the customer was shown
  /// between the quote and the tap (0366).
  static const totalMoved = 'place_order:total_moved';

  /// No stored address to deliver to. Not a server code: the app has to say
  /// plainly that there is no address, and the customer cannot order yet.
  static const noAddress = 'place_order:no_address';

  /// True when the failure is the missing-address one, so checkout can route to
  /// the address screen instead of dead-ending.
  bool get isMissingAddress => code == noAddress;

  /// True when the server priced the order differently from the total the
  /// customer saw: the screen re-prices and asks again rather than failing.
  bool get isTotalMoved => code == totalMoved;

  /// The profile gate code: the customer has no users row, or no name and
  /// phone yet (0039).
  static const missingProfile = 'place_order:profile_incomplete';

  /// True when the profile is what is missing, so checkout routes to the gate.
  bool get isMissingProfile => code == missingProfile;

  @override
  String toString() => 'OrderFailure($code)';
}

/// The ordering path the cart and the tracking screen use.
abstract interface class OrderPlacement {
  /// The customer's default address, or null when they have none stored.
  Future<CustomerAddress?> defaultAddress();

  /// What the profile is missing, in one answer (0039).
  Future<ProfileStatus> profileStatus();

  /// The one writer for the customer's name and phone. Both optional, so the
  /// screen can save what the customer typed; returns the new status.
  Future<ProfileStatus> saveProfile({String? name, String? phone});

  /// Saves an address for the customer and returns it. The server builds the
  /// point from the coordinates and keeps one default; the app never writes the
  /// table itself.
  ///
  /// The point is optional (0175). A customer who gives no fix saves a typed
  /// address with both coordinates null, and the absent point is the mark the
  /// rider's card reads as "no pin": send both numbers or neither, never one.
  Future<CustomerAddress> addAddress({
    required String line,
    required String phone,
    double? latitude,
    double? longitude,
    String? label,
    String? floor,
    String? apartment,
    String? landmark,
    String? note,
  });

  /// Places the order and returns the new order id. A delivery order goes to
  /// the default address; a pickup order goes to no address at all. Throws
  /// [OrderFailure] with the server's code.
  Future<String> placeOrder(PlaceOrderRequest request);

  /// Cancels the whole order. The server re-checks the window and acceptance
  /// (rules-v1 6.1); the caller's own check is only for the button state.
  Future<void> cancelOrder(String orderId, {String reason = ''});
}
