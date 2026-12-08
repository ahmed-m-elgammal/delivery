import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';

/// The tabs at the top of the rider home: the live deliveries, the money, and
/// the history. One tap between them, no bottom bar and no second entry point
/// (the approved plan's shape). The strip is chips because shared_ui has no
/// segmented tab bar, and a second tab bar in the app would be a component to
/// keep in step with the first.
///
/// The three are separate questions and the screens behind them do not overlap:
/// what is on my hands now, what it is worth to me, and what I have finished.
/// History is only there when the app was wired with a reader for it, so a
/// build without one shows two tabs rather than a tab that leads nowhere.
class RiderHomeTabs extends StatelessWidget {
  const RiderHomeTabs({
    required this.index,
    required this.onSelected,
    required this.now,
    required this.money,
    this.history,
    super.key,
  });

  /// 0 is [now], 1 is [money], 2 is [history].
  final int index;

  final ValueChanged<int> onSelected;
  final Widget now;
  final Widget money;
  final Widget? history;

  /// The key on the quiet track behind the chips, so a test can prove no chip
  /// sits outside it.
  static const trackKey = Key('rider_home_tabs_track');

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final tabs = <(String, int)>[
      (l10n.riderDoneTabNow, 0),
      (l10n.riderDoneTabDone, 1),
      if (history != null) (l10n.riderDoneTabHistory, 2),
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.xs,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(
                  _fittedScale(context, tabs, constraints.maxWidth),
                ),
              ),
              child: _track(tabs),
            ),
          ),
        ),
        // every tab stays mounted, so a switch back to the list does not
        // re-read the orders and the money tab keeps the page it had
        Expanded(
          child: AppTabSwitcher(
            index: index,
            children: [now, money, ?history],
          ),
        ),
      ],
    );
  }

  /// One control, not buttons side by side: the choices sit inside a single
  /// quiet track, so the selected one reads as the current tab rather than as
  /// the screen's primary action. Each chip is as wide as its own word, so no
  /// word is ever cut and no corner leaves the track.
  Widget _track(List<(String, int)> tabs) => Center(
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        key: trackKey,
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          color: AppColors.quietSurface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, tab) in tabs.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpacing.xs),
              AppChip(
                label: tab.$1,
                selected: index == tab.$2,
                dense: true,
                onSelected: (_) => onSelected(tab.$2),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  /// The text scale the strip draws its labels at: the phone's own, unless the
  /// three words at that scale are wider than the strip has room for.
  ///
  /// They have to be whole at 1.3 on a 320-point phone, and three chips sized to
  /// their words do not fit there: the words alone need 292 of the 272 points
  /// the strip has in English and 309 in Arabic. A scroll would cut the third
  /// word at the edge, which is the defect this replaces, so the strip draws its
  /// own labels a little smaller instead - about 1.05 at 1.3 - and keeps every
  /// chip at its full tap size, because only the text is scaled.
  double _fittedScale(
    BuildContext context,
    List<(String, int)> tabs,
    double maxWidth,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final style =
        Theme.of(context).textTheme.labelLarge ??
        Theme.of(context).textTheme.bodyMedium;
    final base = style?.fontSize ?? 14;
    final scale = scaler.scale(base) / base;
    final room =
        maxWidth - AppSpacing.xs * 2 - AppSpacing.xs * (tabs.length - 1);
    var natural = 0.0;
    for (final (word, _) in tabs) {
      natural +=
          _wordWidth(word, style, Directionality.of(context), scaler) +
          AppSpacing.sm * 2;
    }
    if (natural <= room) return scale;
    // 0.99 leaves a hair, so a rounding difference cannot push the last chip
    // past the track's edge
    return scale * (room / natural) * 0.99;
  }

  static double _wordWidth(
    String word,
    TextStyle? style,
    TextDirection direction,
    TextScaler scaler,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    return painter.width;
  }
}
