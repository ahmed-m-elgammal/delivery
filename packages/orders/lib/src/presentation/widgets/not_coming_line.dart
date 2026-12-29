import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/order_tracking.dart';

/// The shops that said no, read out the way a person would say them.
///
/// Two are "A and B", three are "A, B and C". The separator and the word before
/// the last name are copy, so they come from the localizations: Arabic uses its
/// own comma and attaches its waw to the last name.
String refusedVendorsJoined(OrdersLocalizations l10n, List<String> names) {
  if (names.isEmpty) return '';
  if (names.length == 1) return names.single;
  final head = names.sublist(0, names.length - 1).join(l10n.listSeparator);
  return '$head${l10n.listAndLast}${names.last}';
}

/// How a part that is not coming ended, which is what the line has to say.
///
/// The difference matters: a shop that refused did not accept the order, while
/// a customer refusal means the shop did accept, cooked, and handed the food
/// over. One sentence for both blames the wrong side.
enum NotComingEnding {
  /// The shop said no. Nothing was cooked.
  shopRefused,

  /// The customer refused the food at the door (0212).
  customerRefused,

  /// Any other ending that leaves the food not coming: a cancel, or a step this
  /// build has no sentence for. It is the safe net, and it says the least.
  other,
}

/// Which of the three endings this part had.
NotComingEnding endingOf(OrderPartTracking part) {
  final step = part.currentStep;
  if (step.kind == OrderStepKind.reject) return NotComingEnding.shopRefused;
  if (part.refusal != null || step.code == OrderStepCodes.refused) {
    return NotComingEnding.customerRefused;
  }
  return NotComingEnding.other;
}

/// The one line the tracking screen draws for what is not coming.
///
/// The sentence is chosen by what happened: a shop that refused must not be
/// blamed for a refusal the customer made. There is no amount in it at all -
/// Ali's call, 30 Dec 2026 - because the money card below carries the only
/// figure on the screen, and a number in the line beside it invites the
/// customer to subtract.
String notComingLine(
  OrdersLocalizations l10n,
  List<OrderPartTracking> parts,
  String languageCode,
) {
  final names = [for (final part in parts) part.vendorName(languageCode)];
  final single = names.length == 1;
  final joined = refusedVendorsJoined(l10n, names);

  final endings = {for (final part in parts) endingOf(part)};
  // A mixed order has no single ending to report, so it takes the neutral
  // sentence rather than blaming one side for both.
  final ending = endings.length == 1 ? endings.single : NotComingEnding.other;

  switch (ending) {
    case NotComingEnding.shopRefused:
      return single
          ? l10n.trackingShopRefusedOne(names.single)
          : l10n.trackingShopRefusedMany(joined);
    case NotComingEnding.customerRefused:
      // one form for one shop and for several: the possessive after a verb is
      // where a plural goes wrong, so there is no plural to get wrong
      return l10n.trackingYouRefused(joined);
    case NotComingEnding.other:
      return single
          ? l10n.trackingNotComingOne(names.single)
          : l10n.trackingNotComingMany(joined);
  }
}

/// One line under the tracker saying what is not coming (Ali, 30 Dec 2026).
///
/// This is all the screen adds for a refused or rejected part: a sentence, no
/// card, no pill, no border. The bag cards above already carry the pill, the
/// shop and its own money, and the money card below carries the total, so the
/// line only has to say what happened and what it cost.
///
/// It draws nothing when every part is still coming, and it carries no number:
/// the money card below is the one place the screen states a figure.
class NotComingLine extends StatelessWidget {
  const NotComingLine({required this.order, super.key});

  final OrderTrackingDetail order;

  @override
  Widget build(BuildContext context) {
    final parts = order.partsNotComing;
    if (parts.isEmpty) return const SizedBox.shrink();
    final languageCode = Localizations.localeOf(context).languageCode;
    return Text(
      notComingLine(OrdersLocalizations.of(context), parts, languageCode),
      style: Theme.of(
        context,
      ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
    );
  }
}
