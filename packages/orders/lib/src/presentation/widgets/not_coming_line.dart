import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/order_tracking.dart';

/// The shops that said no, read out the way a person would say them.
///
/// Two are "A and B", three are "A, B and C". Arabic joins the last name with
/// its own waw and separates the others with its own comma.
String refusedVendorsJoined(List<String> names, String languageCode) {
  if (names.isEmpty) return '';
  if (names.length == 1) return names.single;
  final arabic = languageCode == 'ar';
  final head = names.sublist(0, names.length - 1).join(arabic ? '، ' : ', ');
  return '$head${arabic ? ' و' : ' and '}${names.last}';
}

/// One line under the tracker saying what is not coming (Ali, 30 Dec 2026).
///
/// This is all the screen adds for a refused or rejected part: a sentence,
/// no card, no pill, no border. The bag cards above already carry the pill,
/// the shop and its own money, and the money card below carries the total, so
/// the line only has to say what happened and what it cost.
///
/// It draws nothing when every part is still coming, and its amount is the sum
/// of the not-coming parts' own `items_total` with no other arithmetic - the
/// server's numbers, added, nothing inferred.
class NotComingLine extends StatelessWidget {
  const NotComingLine({required this.order, super.key});

  final OrderTrackingDetail order;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final parts = order.partsNotComing;
    if (parts.isEmpty) return const SizedBox.shrink();
    final languageCode = Localizations.localeOf(context).languageCode;
    final off = parts.fold<int>(0, (sum, part) => sum + part.totalPiasters);
    final amount = l10n.moneyAmount(
      AppNumberFormat.egpFromPiasters(off, languageCode),
      l10n.currencyEgp,
    );
    final names = [for (final part in parts) part.vendorName(languageCode)];
    return Text(
      names.length == 1
          ? l10n.trackingRefusedLineOne(names.single, amount)
          : l10n.trackingRefusedLineMany(
              refusedVendorsJoined(names, languageCode),
              amount,
            ),
      style: Theme.of(
        context,
      ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
    );
  }
}
