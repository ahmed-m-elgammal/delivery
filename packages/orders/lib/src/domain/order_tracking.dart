/// Order tracking (wireframe 4-tracking, tasks 5.12). Status is data
/// (schema-v1 section 4, tasks 0.9): each part carries its flow, the
/// ordered steps from `status_steps`, and the events it has reached.
/// The screen renders whatever the config says; labels come from the
/// step's text key (MVVM audit A10).
///
/// This file keeps the order-level detail and re-exports the two halves it was
/// split into (tasks.md 0.34): the step vocabulary in order_tracking_steps.dart
/// and one part in order_part_tracking.dart. Every symbol that used to be
/// declared here is still reachable through this library.
library;

import 'package:help/help.dart';

import 'order_part_tracking.dart';
import 'order_tracking_steps.dart';

export 'order_part_tracking.dart';
export 'order_tracking_steps.dart';

/// Everything the tracking screen renders, in one fetch.
class OrderTrackingDetail {
  const OrderTrackingDetail({
    required this.displayId,
    required this.vendorCount,
    required this.itemCount,
    required this.totalPiasters,
    this.etaEn,
    this.etaAr,
    required this.parts,
    required this.cancelWindowMin,
    this.helpWhatsappNumber,
    this.note,
    this.scheduledFor,
    this.itemsTotalPiasters = 0,
    this.deliveryFeePiasters = 0,
    this.discountPiasters = 0,
    this.paymentMethod,
  });

  /// The order's own code, rendered verbatim: the server's number printed as
  /// `order_code()` prints it (0134, Ali 71719460), e.g. "MK-000123". The
  /// same string the shop's card, the admin list and support search carry.
  final String displayId;
  final int vendorCount;
  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;

  /// Backend-rendered estimate line, "about X min" (Q-J: preparation
  /// plus travel time). Arrives localized like promo strings
  /// (51996583): digits appear exactly as sent. Null when the backend
  /// has no estimate to give (v1 has no ETA function yet), and the
  /// screen then omits the line rather than showing an invented one.
  final String? etaEn;
  final String? etaAr;

  /// One part per vendor (schema-v1). Never empty.
  final List<OrderPartTracking> parts;

  /// Dashboard setting `cancel_window_min` (default 5, rules-v1 6.1).
  final int cancelWindowMin;

  /// Dashboard setting `help_whatsapp_number` (rules-v1 6.2); null
  /// until Ali provides it, which keeps Help disabled.
  final String? helpWhatsappNumber;

  /// What the customer asked for on this order (`orders.note`, 0232), read by
  /// the order read so the tracking screen can say it back. Free text, and null
  /// when they wrote nothing - which is every order placed before 0232.
  final String? note;

  /// The slot the customer chose for a scheduled order (`orders.scheduled_for`,
  /// 0352), on the device's clock. Null is an order placed for now, which is
  /// every order placed before the picker existed.
  final DateTime? scheduledFor;

  /// The order's items total (`orders.items_total`), integer piasters: the
  /// server's number, shown on the cash card as its own line and never derived
  /// by subtracting the delivery fee from the total.
  final int itemsTotalPiasters;

  /// The delivery fee the order was placed with (`orders.delivery_fee_total`).
  final int deliveryFeePiasters;

  /// The order's own discount (`orders.discount_total`), 0 when none applied.
  final int discountPiasters;

  /// How the order is paid (`orders.payment_method`). v1 places cash only
  /// (AGENTS.md rule 6); a read from before the column was filled answers
  /// null, and [isCashOnDelivery] treats that as cash, which is what it was.
  final String? paymentMethod;

  /// Cash is the only method v1 takes (AGENTS.md rule 6, and 0006 constrains
  /// `payment_method` to 'cash'), so the card that asks for cash at the door is
  /// drawn on the fact and not on the assumption. A read from before the column
  /// was filled answers null, which is cash - it was the only thing it could be.
  /// The day a second method lands, this is the one line that keeps the cash
  /// card off it.
  bool get isCashOnDelivery => paymentMethod == null || paymentMethod == 'cash';

  /// Whether the read carried a money breakdown to draw. A caller that built a
  /// detail by hand without one - a fixture, a preview - gets no breakdown rows
  /// rather than three rows of zero.
  bool get hasMoneyBreakdown =>
      itemsTotalPiasters > 0 || deliveryFeePiasters > 0 || discountPiasters > 0;

  /// The customer collects this order from the branch: no rider is coming, so
  /// nothing here is paid "at the door".
  bool get isPickup =>
      parts.isNotEmpty &&
      parts.every((part) => part.flowCode == OrderFlows.pickup);

  /// Whether one rider collects for the whole order - the only case where "have
  /// this cash ready at the door" is a true sentence.
  ///
  /// Two conditions, and both are needed. One part, because the money at the
  /// door is the part's own `cash_to_collect_piasters` (0101): one amount per
  /// bag, and null for a bag whose part is still in flight while another is
  /// delivered, so an order total said as cash-ready on a two-vendor order is a
  /// number no rider will ask for. And not a pickup, because a pickup part is
  /// one part with no rider at all - "at the door" would be a door nobody comes
  /// to.
  ///
  /// Do not "fix" this by printing the total anyway.
  bool get oneBagAtTheDoor => parts.length == 1 && !isPickup;

  /// When the order was placed: the earliest first event.
  DateTime? get placedAt {
    DateTime? earliest;
    for (final part in parts) {
      final at = part.reachedAt(OrderStepCodes.placed);
      if (at != null && (earliest == null || at.isBefore(earliest))) {
        earliest = at;
      }
    }
    return earliest;
  }

  /// The part the one headline line names: the bag still moving, and the
  /// refusal when nothing is moving.
  ///
  /// Two decisions, written down separately because they are not the same one.
  ///
  /// The fallback is the rule itself: when nothing is moving there is no moving
  /// part to name, so the refusal speaks. That answers every ending without a
  /// further choice - two refused bags show refused, refused beside delivered
  /// shows refused, an order that all arrived shows delivered.
  ///
  /// The moving-bag clause is a second, separate decision: among the bags still
  /// moving, the LEAST advanced one leads. It used to be the most advanced, and
  /// that made the line go backwards - bag A advances to on the way, A arrives,
  /// and the headline drops to the other bag's preparing, which also changes the
  /// note's vendor and fires the step haptic. A progress line that regresses is
  /// worse than a dull one. The least advanced bag only ever moves forward, and
  /// on a single-bag order - the common case - the two answers are the same.
  ///
  /// A refused bag is not the headline while anything is moving because the
  /// headline says what is happening now: the refusal is already on its own card
  /// with its money line, and the customer who refused knows they refused.
  ///
  /// This picks which part's server-set step the headline names; it never
  /// computes a status. When several bags were refused the first in the order's
  /// own part list speaks for them, and that list is ordered by the read itself
  /// (`order_parts.order` on the embed), because PostgREST promises no order
  /// without one.
  OrderPartTracking get headlinePart {
    final moving = parts.where((part) => !part.isStopped && !part.isFinished);
    if (moving.isNotEmpty) {
      var lead = moving.first;
      for (final part in moving) {
        if (part.currentPosition < lead.currentPosition) lead = part;
      }
      return lead;
    }
    final refused = refusedParts;
    if (refused.isNotEmpty) return refused.first;
    // nothing moving and nothing refused: the order ended, so name how it ended
    var last = parts.first;
    for (final part in parts) {
      if (part.currentPosition > last.currentPosition) last = part;
    }
    return last;
  }

  /// The parts are not all on the same step, so the headline above is naming one
  /// bag rather than the order.
  bool get partsDisagree {
    if (parts.length < 2) return false;
    final code = parts.first.currentStep.code;
    return parts.any((part) => part.currentStep.code != code);
  }

  /// The parts that carry a refusal decision.
  List<OrderPartTracking> get refusedParts =>
      parts.where((part) => part.refusal != null).toList();

  /// The bags whose food is not coming (a rejected or refused part).
  ///
  /// This is the split the tracking screen draws: these go under "not
  /// coming", everything else stays under "still coming". A rejected part has
  /// no refusal decision row, which is why this reads the step as well as the
  /// decision - [refusedParts] alone would miss every shop rejection.
  List<OrderPartTracking> get partsNotComing =>
      parts.where((part) => part.isNotComing).toList();

  /// Whether the one headline line needs a vendor beside it.
  ///
  /// Two cases, and the second is why this is not just [partsDisagree]: when
  /// more than one bag was refused every refused part sits on the same step, so
  /// the parts "agree" - and the vendor is then the only thing that says which
  /// food is not coming. Naming one bag without naming whose it is would be
  /// worse than saying nothing.
  bool get headlineNamesOneBag => partsDisagree || refusedParts.length > 1;

  /// Every part was cancelled or rejected: nothing is on its way, so
  /// the estimate no longer applies.
  bool get allStopped => parts.every((p) => p.isStopped);

  /// Every part has reached the last step of its flow and none stopped early,
  /// so the order is delivered: the tracking screen shows the delivered art.
  bool get allDelivered => parts.isNotEmpty && parts.every((p) => p.isFinished);

  /// Nothing on the order can still move: every part was cancelled, rejected
  /// or delivered. A part delivered before the rest was cancelled counts too,
  /// which is why this is not `allStopped || allDelivered`. A finished order
  /// has nothing left to cancel, so the screen leaves the cancel card out
  /// rather than explaining a restriction that no longer applies.
  bool get isOver =>
      parts.isNotEmpty && parts.every((p) => p.isStopped || p.isFinished);

  /// Customer cancel (rules-v1 6.1, 6.4/Q20): whole order only, and only while
  /// no shop has accepted it.
  ///
  /// Ali's rule, 27 Dec 2026: an order can be cancelled until a shop takes it.
  /// Once a shop has accepted and started preparing, cancelling is a support
  /// conversation, not a button - so there is no window here and no clock. The
  /// server's cancellable_until column still exists and no longer decides
  /// anything (0363).
  ///
  /// A bag a rider is already carrying closes it too (0242). The server refuses
  /// that cancel with `cancel_order:past_pickup`, because a cancel writes no
  /// ledger row: the rider's fee would not exist and the customer's cash in his
  /// hand would be off the books. The single-vendor case is already closed by
  /// hasAccepted; the multi-vendor one is not - one shop has taken its order and
  /// a rider has the bag while the other has not answered - so it is checked
  /// here.
  ///
  /// Multi-vendor keeps Q20 as it stands: one shop answering does not lock the
  /// order, every shop answering does. The server's gate is 0363's and
  /// [OrderPartTracking.hasAccepted] is the app's copy of it, arm for arm - the
  /// arms are exactly where the two sides drift, so a change to one belongs in
  /// the other in the same patch.
  bool get cancelAvailable {
    // The app's copy of the server's `not ss.is_terminal` (0363): a part is
    // moving unless its step is a cancel or a reject. Two predicates, nothing
    // asserts they agree - if a flow ever gains a terminal step of another
    // kind, this is where the app and the server part company.
    final open = parts.where((p) => !p.isStopped);
    if (open.any((p) => p.isWithRider)) return false;
    return open.any((p) => !p.hasAccepted);
  }

  /// Estimate in the active locale.
  String? eta(String languageCode) => languageCode == 'ar' ? etaAr : etaEn;

  /// The support line this order offers (rules-v1 6.2): the dashboard's
  /// `help_whatsapp_number` by phone call or WhatsApp, with the order
  /// number in the message. Nothing configured means no support controls
  /// at all, never a button that does nothing.
  SupportContacts get support => SupportContacts(helpWhatsappNumber);
}
