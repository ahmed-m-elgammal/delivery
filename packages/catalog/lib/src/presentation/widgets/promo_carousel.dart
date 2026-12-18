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
    _controller.dispose();
    _stop();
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
    final gap = widget.promos.length > 1 ? AppSpacing.sm : 0.0;
    return Column(
      children: [
        // The card sizes to its own content and the row takes the tallest
        // card's height, so text the customer has scaled up makes the card
        // taller instead of being clipped by a fixed box. The box this
        // replaces was 112: enough for one line of each of the three parts at
        // 100%, short by about nine at 130% and about twenty-four at 200%,
        // which is why the title and then the subtitle were cut off.
        //
        // The minimum keeps 100% exactly where it was, so nothing below the
        // carousel moves. The invisible stack is the measurer: every card laid
        // out at the pager's own width, their tallest box counted. It never
        // paints, never takes a tap and is hidden from a screen reader, so the
        // only card a customer or a reader meets is the one on screen.
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = constraints.maxWidth - gap;
            return ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSize.promoCard),
              child: Stack(
                children: [
                  SizedBox(
                    width: constraints.maxWidth,
                    child: ExcludeSemantics(
                      child: Opacity(
                        opacity: 0,
                        child: IgnorePointer(
                          child: Stack(
                            alignment: AlignmentDirectional.topStart,
                            children: [
                              for (final promo in widget.promos)
                                SizedBox(
                                  width: cardWidth,
                                  child: PromoCard(promo: promo),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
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
                          padding: EdgeInsetsDirectional.only(end: gap),
                          child: PromoCard(
                            promo: widget.promos[index],
                            onTap: widget.promoTap?.call(widget.promos[index]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        if (widget.promos.length > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          PromoCarouselDots(count: widget.promos.length, activeIndex: _page),
        ],
      ],
    );
  }
}
