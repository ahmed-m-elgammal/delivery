import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/promo.dart';
import 'promo_card.dart';
import 'promo_carousel_dots.dart';

/// Promo card carousel (wireframe 1-home: two cards plus dots under
/// them). It moves to the next card on its own every
/// [AppMotion.carouselAdvance], so a customer who never touches it still
/// sees every promo; a finger down (a drag or a tap) pauses it and
/// lifting the finger starts it again from the card on screen. With
/// motion off (reduced motion, tests) it stays where the customer puts
/// it.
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
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // AppMotion reads MediaQuery, so this is the first place the
    // auto-advance decision can be made; it re-runs on a locale or
    // theme change.
    _syncTimer();
  }

  @override
  void dispose() {
    _stop();
    _controller.dispose();
    super.dispose();
  }

  /// Runs the auto-advance only when there is somewhere to advance to
  /// and motion is allowed.
  void _syncTimer() {
    if (widget.promos.length < 2 || !AppMotion.on(context)) {
      _stop();
      return;
    }
    _timer ??= Timer.periodic(AppMotion.carouselAdvance, (_) => _advance());
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _advance() {
    // nothing on screen to animate yet
    if (!mounted || !_controller.hasClients) return;
    final next = (_page + 1) % widget.promos.length;
    _controller.animateToPage(
      next,
      duration: AppMotion.resolve(context, AppMotion.page),
      curve: AppMotion.enter,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: AppSize.promoCardFor(context),
          child: Listener(
            // a finger down pauses the auto-advance whether it turns
            // into a drag or a tap; lifting starts it again
            onPointerDown: AppMotion.carouselPauseOnTouch
                ? (_) => _stop()
                : null,
            onPointerUp: AppMotion.carouselPauseOnTouch
                ? (_) => _syncTimer()
                : null,
            onPointerCancel: AppMotion.carouselPauseOnTouch
                ? (_) => _syncTimer()
                : null,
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
        ),
        if (widget.promos.length > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          PromoCarouselDots(count: widget.promos.length, activeIndex: _page),
        ],
      ],
    );
  }
}
