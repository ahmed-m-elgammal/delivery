import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/promo.dart';

/// Promo card carousel with a dot indicator
/// (wireframe 1-home: two cards plus dots under them).
class PromoCarousel extends StatefulWidget {
  const PromoCarousel({required this.promos, super.key});

  final List<Promo> promos;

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
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
              child: _PromoCard(promo: widget.promos[index]),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < widget.promos.length; i++)
              Container(
                width: AppSpacing.sm,
                height: AppSpacing.sm,
                margin: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i == _page
                      ? AppColors.primary
                      : Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PromoCard extends StatelessWidget {
  const _PromoCard({required this.promo});

  final Promo promo;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    return AppCard(
      color: AppColors.primarySoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppStatusPill(
            label: promo.badge(languageCode),
            tone: AppStatusTone.neutral,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            promo.title(languageCode),
            style: textTheme.titleMedium
                ?.copyWith(fontWeight: AppFontWeights.emphasis),
          ),
          Text(
            promo.subtitle(languageCode),
            style:
                textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
