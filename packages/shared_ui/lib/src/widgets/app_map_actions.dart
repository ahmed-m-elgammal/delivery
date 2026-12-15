import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_button.dart';

/// The way to one stop: the route as the filled button, the phone as the quiet
/// icons beside it.
///
/// Directions is the action a rider takes at every stop, so it takes the filled
/// button and the width; the call and the WhatsApp chat are the rarer ones and
/// read as icons, so the two never look interchangeable. Each side is drawn
/// only when its action is given: no pin and no address draws no route button,
/// no dialler draws no call, no number draws no WhatsApp, and a screen with
/// none of them draws no row at all.
class AppMapActions extends StatelessWidget {
  const AppMapActions({
    required this.directionsLabel,
    required this.callLabel,
    this.whatsAppLabel,
    this.onDirections,
    this.onCall,
    this.onWhatsApp,
    this.pinned = true,
    super.key,
  }) : assert(
         onWhatsApp == null || whatsAppLabel != null,
         'a WhatsApp button needs its label for the tooltip',
       );

  /// Already-localized label for the route button (rule 2).
  final String directionsLabel;

  /// Already-localized name for the call button, which is an icon (rule 2).
  final String callLabel;

  /// Already-localized name for the WhatsApp button, which is an icon (rule 2).
  /// Only read when [onWhatsApp] is given.
  final String? whatsAppLabel;

  /// Opens the route; null leaves the route button out.
  final VoidCallback? onDirections;

  /// Opens the dialler; null leaves the call button out.
  final VoidCallback? onCall;

  /// Opens a WhatsApp chat with the same number; null leaves that button out,
  /// which is what a number the app cannot put in international form looks
  /// like as well.
  final VoidCallback? onWhatsApp;

  /// True when the stop carries a pin, so the button routes to the door.
  /// False searches the text address instead, and says so.
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final route = onDirections == null
        ? null
        : AppButton(
            label: directionsLabel,
            leading: Icon(
              pinned ? Icons.directions_rounded : Icons.search_rounded,
              size: AppIconSize.meta,
            ),
            onPressed: onDirections,
          );
    final call = onCall == null
        ? null
        : AppButton(
            icon: const Icon(Icons.call_rounded, size: AppIconSize.meta),
            tooltip: callLabel,
            kind: AppButtonKind.secondary,
            onPressed: onCall,
          );
    // Gated on the label as well as the callback: the assert below catches a
    // caller that passes one without the other in debug, and this keeps the
    // same mistake from drawing a button with no name in release.
    final whatsApp = onWhatsApp == null || whatsAppLabel == null
        ? null
        : AppButton(
            // The same bubble the profile's WhatsApp row uses. The filled
            // `chat_bubble_rounded` was a solid blob at this size, and the
            // outline one read as an empty box: neither is legible without a
            // word beside it, which the square form does not have.
            icon: const Icon(Icons.chat_rounded, size: AppIconSize.meta),
            tooltip: whatsAppLabel,
            kind: AppButtonKind.secondary,
            onPressed: onWhatsApp,
          );
    if (route == null && call == null && whatsApp == null) {
      return const SizedBox.shrink();
    }
    if (route == null) {
      // No route to offer: each action keeps its word instead of a bare
      // square, because a square with nothing beside it leaves the rider
      // guessing what it does.
      final labelled = [
        if (call != null)
          AppButton(
            label: callLabel,
            leading: const Icon(Icons.call_rounded, size: AppIconSize.meta),
            kind: AppButtonKind.secondary,
            onPressed: onCall,
          ),
        if (whatsApp != null)
          AppButton(
            label: whatsAppLabel,
            leading: const Icon(Icons.chat_rounded, size: AppIconSize.meta),
            kind: AppButtonKind.secondary,
            onPressed: onWhatsApp,
          ),
      ];
      if (labelled.length == 1) {
        return SizedBox(
          height: AppSize.primaryAction,
          width: double.infinity,
          child: labelled.single,
        );
      }
      return Row(
        children: [
          Expanded(
            child: SizedBox(
              height: AppSize.primaryAction,
              child: labelled.first,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: SizedBox(
              height: AppSize.primaryAction,
              child: labelled.last,
            ),
          ),
        ],
      );
    }
    final squares = <Widget>[?call, ?whatsApp];
    if (squares.isEmpty) {
      // A stop with no number at all: the route alone, with no gap and no
      // empty row under it.
      return SizedBox(height: AppSize.primaryAction, child: route);
    }
    if (squares.length == 1) {
      // One icon beside the filled button: the row that has always shipped, and
      // the label keeps the room it needs.
      return Row(
        children: [
          Expanded(
            child: SizedBox(height: AppSize.primaryAction, child: route),
          ),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: AppSize.primaryAction,
            height: AppSize.primaryAction,
            child: squares.single,
          ),
        ],
      );
    }
    // Two icons cannot share the row with the filled button on a 320-point
    // phone at text scale 1.3: "Find address" was cut to "Find addre" and
    // "دوّر على العنوان" lost its last word. The route keeps the full width it
    // needs and the two contacts sit under it, at the end of the line, in the
    // order the reader's direction puts them.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: AppSize.primaryAction, child: route),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (var i = 0; i < squares.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: AppSize.primaryAction,
                height: AppSize.primaryAction,
                child: squares[i],
              ),
            ],
          ],
        ),
      ],
    );
  }
}
