import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/promo.dart';
import 'promo_card.dart';

/// Promo card carousel with a dot indicator
/// (wireframe 1-home: two cards plus dots under them).
class PromoCarousel extends StatefulWidget {
  const PromoCarousel({required this.promos, this.onPromoTap, super.key});

  final List<Promo> promos;

  /// Tap on a promo that has an action.
  final ValueChanged<Promo>? onPromoTap;

  @override
  State<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<PromoCarousel> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  VoidCallback? _tapFor(Promo promo) {
    final onTap = widget.onPromoTap;
    if (onTap == null || promo.action == null) return null;
    return () => onTap(promo);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: AppSize.promoCard,
          child: PageView.builder(
            controller: _controller,
            onPageChanged: (page) => setState(() => _page = page),
            itemCount: widget.promos.length,
            itemBuilder: (context, index) => Padding(
              padding: EdgeInsetsDirectional.only(
                end: widget.promos.length > 1 ? AppSpacing.sm : 0,
              ),
              child: PromoCard(
                promo: widget.promos[index],
                onTap: _tapFor(widget.promos[index]),
              ),
            ),
          ),
        ),
        if (widget.promos.length > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.promos.length; i++)
                Container(
                  width: AppSpacing.sm,
                  height: AppSpacing.sm,
                  margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _page
                        ? AppColors.primary
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
