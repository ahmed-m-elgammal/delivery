import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/promo.dart';
import 'promo_card.dart';

/// Promo card carousel with a dot indicator
/// (wireframe 1-home: two cards plus dots under them).
class PromoCarousel extends StatefulWidget {
  const PromoCarousel({required this.promos, this.promoTap, super.key});

  final List<Promo> promos;

  /// Tap for a promo, null when that card is not tappable.
  final VoidCallback? Function(Promo promo)? promoTap;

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
                onTap: widget.promoTap?.call(widget.promos[index]),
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
