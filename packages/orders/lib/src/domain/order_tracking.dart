/// Order tracking (wireframe 4-tracking, tasks 5.12). Status is data
/// (schema-v1 section 4, tasks 0.9): each part carries its flow, the
/// ordered steps from `status_steps`, and the events it has reached.
/// The screen renders whatever the config says; labels come from the
/// step's text key (MVVM audit A10).
library;

import 'package:help/help.dart';

/// Who wrote an order event (`order_events.actor_role`). The app only needs to
/// tell a decision the vendor made from one the server made for it.
abstract final class OrderActorRoles {
  /// The server itself: `place_order` accepts a part whose items need no
  /// preparation at placement (0119, 0166), and the customer's cancel window
  /// survives that (0120). An `accepted` event with this role is not the vendor
  /// taking the order.
  static const system = 'system';
}

/// Codes the app itself must recognize in every flow (schema-v1
/// default steps). Everything else is rendered from the config.
abstract final class OrderStepCodes {
  /// First step of every flow.
  static const placed = 'placed';

  /// The vendor accepted: customer cancel closes (rules-v1 6.1).
  static const accepted = 'accepted';

  /// The rider has the food in his bag (0242). From here a cancel writes no
  /// money at all, so the server refuses a whole-order cancel.
  static const pickedUp = 'picked_up';

  /// The rider is on his way to the door (0242), the other half of the same
  /// line: the bag and the cash are his from pickup on.
  static const onTheWay = 'on_the_way';

  /// The customer refused the food at the door (0212). Terminal, like the
  /// vendor's reject: nothing advances a refused part (0379).
  static const refused = 'refused';
}

/// The flows the config names (`flows.code`, 0005).
abstract final class OrderFlows {
  /// The customer collects from the branch instead of a rider coming.
  static const pickup = 'pickup';
}

/// A step's kind (`status_steps.kind`).
enum OrderStepKind { normal, cancel, reject }

/// One row of `status_steps` for the part's flow.
class OrderStatusStep {
  const OrderStatusStep({
    required this.code,
    required this.position,
    required this.textKey,
    this.kind = OrderStepKind.normal,
    this.isTerminal = false,
  });

  final String code;

  /// Order within the flow (`position`).
  final int position;

  /// Customer text key, localized in the app (`text_key`).
  final String textKey;

  final OrderStepKind kind;

  /// Final step of the flow (`is_terminal`).
  final bool isTerminal;
}

/// A step a vendor part has reached (`order_events`).
class OrderStepEvent {
  const OrderStepEvent({
    required this.code,
    required this.at,
    this.actorRole = '',
  });

  final String code;

  /// When it happened; the view formats it via AppDateFormat.
  final DateTime at;

  /// Who wrote the event (`order_events.actor_role`), empty when the read did
  /// not carry one. Only [OrderActorRoles.system] changes a rule here.
  final String actorRole;
}

/// What a refused part's decision says to the customer (0212, 0217): the reason
/// code in their own words, and what it cost them. The amounts and the payers
/// are the ones stamped on the decision when it was made, so a policy change
/// tomorrow does not rewrite what today cost.
class OrderPartRefusal {
  const OrderPartRefusal({
    required this.reasonCode,
    this.feePiasters = 0,
    this.foodPiasters = 0,
    this.returnablePiasters = 0,
    this.payerFee,
    this.payerFood,
    this.payerReturnable,
  });

  final String reasonCode;
  final int feePiasters;
  final int foodPiasters;
  final int returnablePiasters;
  final String? payerFee;
  final String? payerFood;
  final String? payerReturnable;

  /// What the customer was charged: only the cost lines the map puts on them.
  int get chargedPiasters =>
      (payerFee == 'customer' ? feePiasters : 0) +
      (payerFood == 'customer' ? foodPiasters : 0) +
      (payerReturnable == 'customer' ? returnablePiasters : 0);
}

/// One vendor part's tracking card and timeline (rules-v1 section 4:
/// one part per vendor, each with its own status and flow).
class OrderPartTracking {
  const OrderPartTracking({
    required this.vendorNameEn,
    required this.vendorNameAr,
    required this.itemCount,
    required this.totalPiasters,
    required this.flow,
    required this.events,
    this.flowCode = '',
    this.acceptedAt,
    this.cancellableUntil,
    this.autoConfirm,
    this.refusal,
  });

  /// The part's flow (`order_parts.flow_code`): `pickup` when the customer
  /// collects, a delivery flow otherwise.
  final String flowCode;

  /// Vendor names are backend content and arrive localized.
  final String vendorNameEn;
  final String vendorNameAr;
  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;

  /// The part's flow (delivery or pickup variants differ), ordered by
  /// position. Never empty.
  final List<OrderStatusStep> flow;

  /// The refusal decision, when this part was refused. Null for every other
  /// part, which is why the card can ask one question instead of inferring it
  /// from a status code.
  final OrderPartRefusal? refusal;

  /// Steps already reached, in order. May be empty before the first
  /// event lands; the part then shows the flow's first step.
  final List<OrderStepEvent> events;

  /// `order_parts.accepted_at`, the column the server writes when a part is
  /// accepted. The cancel rule is the server's and it reads this column, so the
  /// app reads the same column rather than inferring acceptance from the event
  /// list - that inference is what drifted from the server once already (0120).
  final DateTime? acceptedAt;

  /// `vendors.auto_confirm`: the shop's board takes an order by itself, and the
  /// part is marked ready in the same commit the order lands in (0355). The
  /// server counts that as *not* the shop answering the customer until a rider
  /// has the bag (0363), so this flag is part of the cancel rule, not a detail
  /// of the vendor row: without it the app cannot mirror the rule.
  ///
  /// Null means the read could not tell - an embed that did not resolve, a
  /// backend whose schema cache lacks the column, a row this user cannot see.
  /// That is not the same as false, and it must not be read as it: false means
  /// "this shop is not on auto", so a lost flag would hide Cancel on exactly
  /// the orders this arm exists to keep cancellable. The two failures are not
  /// symmetric - a Cancel the server refuses is a visible, reportable tap; a
  /// Cancel that was never drawn is silent - so unknown takes the cautious side
  /// and counts as unanswered, and the server stays the final word.
  ///
  /// [hasAccepted] is its only legitimate reader. Anywhere else, `autoConfirm
  /// ?? false` is a decision taken on a flag the read could not see, which is
  /// how the hidden-button bug comes back - and it comes back silently.
  final bool? autoConfirm;

  /// `order_parts.cancellable_until`, the instant the server will stop accepting
  /// a cancel. It is the column cancel_order reads, so the app reads it too
  /// instead of recomputing a window: for a scheduled order it is an hour before
  /// the slot (0352), for an order for now it is the window from placement.
  final DateTime? cancellableUntil;

  /// The events in the order they happened. The list arrives in arrival
  /// order, which is not always the order things happened (a retried event can
  /// land after a later one), so the timeline reads this instead of the raw
  /// list.
  List<OrderStepEvent> get eventsInOrder =>
      [...events]..sort((a, b) => a.at.compareTo(b.at));

  OrderStatusStep _byCode(String code) =>
      flow.firstWhere((s) => s.code == code, orElse: () => flow.first);

  /// The part's current step: the reached step furthest along the flow,
  /// else the flow's first.
  ///
  /// By flow position, never by clock. `order_events.at` defaults to `now()`,
  /// and a rider's picked_up, on_the_way and delivered are written in one
  /// transaction (deliver_dash_cycle.sh), so all three carry the same instant:
  /// a latest-timestamp rule then rests on list order, and Dart's `sort` is
  /// not stable. The furthest reached step is what the screen means, and it
  /// answers the same way whatever order the events arrive in.
  OrderStatusStep get currentStep {
    if (events.isEmpty) return flow.first;
    var furthest = _byCode(events.first.code);
    for (final event in events) {
      final step = _byCode(event.code);
      if (step.position > furthest.position) furthest = step;
    }
    return furthest;
  }

  /// Position of the current step in the flow.
  int get currentPosition => currentStep.position;

  /// When a step was reached, or null.
  DateTime? reachedAt(String code) {
    for (final event in eventsInOrder) {
      if (event.code == code) return event.at;
    }
    return null;
  }

  /// The shop took this part. Three arms, because the server has three (0363):
  /// the column it reads is `accepted_at`, the events it filters on are the
  /// system's own, and the shop's `auto_confirm` flag is the third.
  ///
  /// This mirrors the server's `v_unaccepted` arm for arm, and each arm is here
  /// because a case got it wrong before:
  ///   * `accepted_at` null: nobody has answered.
  ///   * still at `accepted` on an event the system wrote: a part with nothing
  ///     to prepare is accepted by place_order itself (0119, 0315), and that is
  ///     not the shop taking the order (0120:63-69).
  ///   * the shop is on `auto_confirm`: its board marks the part ready in the
  ///     same commit the order lands in (0355), and the server does not count
  ///     that as the shop answering either, until a rider has the bag (0363).
  ///
  /// An event with no role (an older build's read) counts as the vendor's,
  /// which is what it meant before 0166 existed.
  bool get hasAccepted {
    if (acceptedAt == null) return false;
    // 0363's third arm, and the one this file used to miss: without it the app
    // hid Cancel on an auto-confirm order the server would have cancelled. The
    // two sides can disagree, and this is the error worth avoiding - a customer
    // who cannot cancel what they are allowed to.
    //
    // `!= false`, not `== true`: a flag the read could not resolve is not a
    // shop that answered. Guessing "answered" there brings the same bug back
    // silently, and a tap the server refuses is the cheaper mistake.
    if (autoConfirm != false && !isWithRider) return false;
    final accepted = events.where((e) => e.code == OrderStepCodes.accepted);
    if (currentStep.code != OrderStepCodes.accepted) return true;
    return !accepted.any((e) => e.actorRole == OrderActorRoles.system);
  }

  /// The rider has the food: the bag is picked up or on the way to the door.
  /// This is the line 0155 draws for handing a bag back and 0242 draws for
  /// cancelling the order, and it is the same line for the same reason - from
  /// here the food is out of the shop and the cash is his to collect.
  bool get isWithRider =>
      currentStep.code == OrderStepCodes.pickedUp ||
      currentStep.code == OrderStepCodes.onTheWay;

  /// A cancel or reject step was reached; the part is finished.
  bool get isStopped => currentStep.kind != OrderStepKind.normal;

  /// This bag's food is not coming: the shop rejected it, or the customer
  /// refused it at the door. Both are terminal in the status machine (0379)
  /// and both end this part without ending the rest of the order, which is why
  /// the tracking screen splits them out instead of drawing them as a step.
  ///
  /// A cancelled part is not here: a cancel is the whole order ending, and the
  /// screen says that in its own words rather than in a section called
  /// "not coming".
  bool get isNotComing =>
      refusal != null ||
      currentStep.code == OrderStepCodes.refused ||
      currentStep.kind == OrderStepKind.reject;

  /// The part reached the last step of its flow and did not stop early, so
  /// it is finished: its timeline dot rests instead of breathing.
  bool get isFinished => !isStopped && currentStep.isTerminal;

  /// Steps the timeline draws: the normal flow, or - when the part
  /// was cancelled or rejected - the steps reached plus that final
  /// cancel/reject step (the unreached rest never happens).
  List<OrderStatusStep> get timeline {
    final normal = flow.where((s) => s.kind == OrderStepKind.normal);
    if (!isStopped) return normal.toList();
    final reached = {for (final e in eventsInOrder) e.code};
    return [...normal.where((s) => reached.contains(s.code)), currentStep];
  }

  /// Vendor name in the active locale.
  String vendorName(String languageCode) =>
      languageCode == 'ar' ? vendorNameAr : vendorNameEn;
}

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
