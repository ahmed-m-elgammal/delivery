import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/branch_hours.dart';

/// The branch's opening hours on the vendor page (tasks 5.6): the week grouped
/// into lines, and a closure named when one is running.
///
/// It shows the times the server sent in Cairo wall clock and says nothing
/// about whether the vendor is open now: that answer is the Open/Closed pill,
/// which comes from `is_open` (0034). Two places deciding "open" would drift.
class VendorHoursBlock extends StatelessWidget {
  const VendorHoursBlock({
    required this.hours,
    this.closure,
    this.branchName,
    super.key,
  });

  /// The week from `vendor_page_hours`; empty when the branch wrote none.
  final List<OpeningWindow> hours;

  /// A holiday or one-off closure running now, when there is one.
  final BranchClosure? closure;

  /// The branch these hours belong to, shown only when the vendor has more than
  /// one branch. Null keeps the plain heading.
  final String? branchName;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    // a window past midnight is open on the next day too, so its tail is part
    // of that day's hours and that day is not closed
    final week = weekWithOvernightTails(hours);
    final lines = hoursLines(week);
    final closed = closedWeekdays(week);
    if (lines.isEmpty && closure == null) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    final valueStyle = textTheme.bodySmall?.copyWith(
      color: AppColors.textSecondary,
    );
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            branchName == null
                ? l10n.vendorHoursTitle
                : l10n.vendorHoursTitleBranch(branchName!),
            style: textTheme.titleSmall?.copyWith(
              fontWeight: AppFontWeights.emphasis,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (closure != null) ...[
            AppBidiText(
              _closedLine(l10n),
              style: valueStyle?.copyWith(color: AppColors.error),
            ),
            if (closure!.reason(languageCode).isNotEmpty)
              AppBidiText(
                l10n.vendorClosedReason(closure!.reason(languageCode)),
                style: valueStyle,
              ),
          ],
          for (final line in lines)
            AppBidiText(
              l10n.vendorHoursLine(_days(l10n, line), _windows(l10n, line)),
              style: valueStyle,
            ),
          // a grouped run must not be read as covering a day the shop is shut
          if (lines.isNotEmpty && closed.isNotEmpty)
            AppBidiText(
              l10n.vendorClosedDays(
                closed
                    .map((weekday) => _day(l10n, weekday))
                    .join(l10n.vendorDaySeparator),
              ),
              style: valueStyle,
            ),
        ],
      ),
    );
  }

  /// "Closed today until X", "Closed until tomorrow X", or the day it ends on.
  /// The server sends the day offset, so the phone never decides what today is.
  String _closedLine(CatalogLocalizations l10n) {
    final ends = closure!;
    final time = _time(l10n, ends.endsAt);
    if (ends.dayOffset <= 0) return l10n.vendorClosedUntil(time);
    if (ends.dayOffset == 1) return l10n.vendorClosedTomorrow(time);
    // DateTime.weekday runs Monday 1 to Sunday 7; the server's weekdays run
    // Sunday 0 to Saturday 6
    return l10n.vendorClosedOn(
      _day(l10n, ends.endsLocal.weekday % 7),
      time,
    );
  }

  /// '09:00' as the customer reads a clock, with the language's own markers.
  String _time(CatalogLocalizations l10n, String hhmm) =>
      formatWallClock(hhmm, am: l10n.timeAm, pm: l10n.timePm);

  /// One window, with the next-day marker when it runs past midnight, or the
  /// all-day line when it opens and closes at the same time.
  String _window(CatalogLocalizations l10n, OpeningWindow window) {
    if (window.isAllDay) return l10n.vendorAllDay;
    final closes = _time(l10n, window.closes);
    return l10n.vendorWindow(
      _time(l10n, window.opens),
      window.closesAfterMidnight ? '$closes${l10n.vendorNextDay}' : closes,
    );
  }

  String _windows(CatalogLocalizations l10n, HoursLine line) => line.windows
      .map((window) => _window(l10n, window))
      .join(l10n.vendorWindowSeparator);

  String _days(CatalogLocalizations l10n, HoursLine line) => line.isRange
      ? l10n.vendorDayRange(
          _day(l10n, line.firstWeekday),
          _day(l10n, line.lastWeekday),
        )
      : _day(l10n, line.firstWeekday);

  /// The server's weekday numbering: 0 = Sunday (0034).
  String _day(CatalogLocalizations l10n, int weekday) => switch (weekday) {
    0 => l10n.vendorDaySun,
    1 => l10n.vendorDayMon,
    2 => l10n.vendorDayTue,
    3 => l10n.vendorDayWed,
    4 => l10n.vendorDayThu,
    5 => l10n.vendorDayFri,
    _ => l10n.vendorDaySat,
  };
}
