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
    this.pending = false,
    this.onTrackOrder,
    this.promoTap,
    super.key,
  });

  final HomeData data;

  /// True while the orders read is still open: the hero keeps the height a card
  /// needs so the list below it does not move when the card arrives.
  final bool pending;

  /// Track action on the active order card.
  final VoidCallback? onTrackOrder;

  /// Tap for the promo hero (new customer), null when not tappable.
  final VoidCallback? Function(Promo promo)? promoTap;

  @override
  Widget build(BuildContext context) {
    final card = switch (data.hero) {
      HomeHeroKind.activeOrder => ActiveOrderCard(
        order: data.activeOrder!,
        onTrack: onTrackOrder,
      ),
      HomeHeroKind.lastOrder => LastOrderCard(order: data.lastOrder!),
      // no fixed height: the hero is the first promo a new customer reads, and
      // a box sized for 100% text clipped it at 130% and above. The card sizes
      // to its own content, exactly as it does in the carousel
      HomeHeroKind.promo => ConstrainedBox(
        // the height the hero had, kept as a minimum so 100% looks exactly as
        // it did, and a raised text size grows the card instead of clipping it
        constraints: const BoxConstraints(minHeight: AppSize.promoCard),
        child: SizedBox(
          width: double.infinity,
          child: PromoCard(
          promo: data.promos.first,
            onTap: promoTap?.call(data.promos.first),
          ),
        ),
      ),
      HomeHeroKind.none => null,
    };
    if (card == null) {
      if (!pending) return const SizedBox.shrink();
      // reserved, not drawn: the same slot the card will take
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.md),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.promoCard),
          child: const SizedBox(width: double.infinity),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: SizedBox(
        width: double.infinity,
        child: pending
            ? ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppSize.promoCard),
                child: card,
              )
            : card,
      ),
    );
  }
}
