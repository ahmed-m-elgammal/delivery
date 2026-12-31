/// One part of an order: its flow, the events it has reached, and the rules the
/// tracking card asks of it (rules-v1 section 4). Split out of
/// order_tracking.dart (tasks.md 0.34); order_tracking.dart re-exports it, so
/// the names below are still reachable from `package:orders/orders.dart` and
/// from the imports that already existed.
library;

import 'order_tracking_steps.dart';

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
