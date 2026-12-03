import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

import '../../domain/home_data.dart';
import '../../domain/promo.dart';
import 'promo_card.dart';

/// The one hero card at the top of home (tasks 5.1): the live order if
/// there is one, otherwise the first promo for a new customer, otherwise
/// the last-order info card. Order again stays on the Orders tab
/// (Ali 52366683). Renders nothing when there is nothing to show.
class HomeHero extends StatelessWidget {
  const HomeHero({
    required this.data,
    this.onTrackOrder,
    this.onPromoTap,
    super.key,
  });

  final HomeData data;

  /// Track action on the active order card.
  final VoidCallback? onTrackOrder;

  /// Tap on the promo hero (new customer).
  final ValueChanged<Promo>? onPromoTap;

  @override
  Widget build(BuildContext context) {
    final card = switch (data.hero) {
      HomeHeroKind.activeOrder => ActiveOrderCard(
        order: data.activeOrder!,
        onTrack: onTrackOrder,
      ),
      HomeHeroKind.lastOrder => LastOrderCard(order: data.lastOrder!),
      HomeHeroKind.promo => SizedBox(
        width: double.infinity,
        height: AppSize.promoCard,
        child: PromoCard(
          promo: data.promos.first,
          onTap: data.promos.first.action == null || onPromoTap == null
              ? null
              : () => onPromoTap!(data.promos.first),
        ),
      ),
      HomeHeroKind.none => null,
    };
    if (card == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: SizedBox(width: double.infinity, child: card),
    );
  }
}
