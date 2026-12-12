/// The vendor page's opening hours, as `vendor_page_hours` returns them
/// (0163): the week in Cairo wall-clock times, and the closure covering now.
///
/// Nothing here decides whether the vendor is open. That answer stays with the
/// server's `is_open` on the card (`vendor_is_open`, 0034); these are display
/// values, which is why the times are printed as the server sent them and never
/// converted to the phone's zone.
library;

/// One opening window: a weekday (0 = Sunday, the server's numbering) and the
/// Cairo wall-clock opening and closing times, 'HH:MM'.
class OpeningWindow {
  const OpeningWindow({
    required this.weekday,
    required this.opens,
    required this.closes,
  });

  final int weekday;
  final String opens;
  final String closes;

  /// A window that opens and closes at the same wall clock time covers the
  /// whole day. Every branch in the real-menu seed writes 00:00 to 00:00 for a
  /// shop that never closes, and `vendor_is_open` (0034) reads it the same way:
  /// closes at or before opens runs one full day.
  bool get isAllDay => opens == closes;

  /// A window that closes before it opens runs past midnight
  /// (`docs/schema-v1.md:39`).
  bool get closesAfterMidnight => !isAllDay && closes.compareTo(opens) < 0;

  /// What makes two days read the same: their windows, in opening order.
  String get signature => '$opens-$closes';
}

/// A holiday or one-off closure that is running now, with the Cairo wall-clock
/// moment it ends and the vendor's own reason when one was written.
class BranchClosure {
  const BranchClosure({
    required this.endsLocal,
    required this.reasonEn,
    required this.reasonAr,
    this.dayOffset = 0,
  });

  final DateTime endsLocal;
  final String reasonEn;
  final String reasonAr;

  /// Whole Cairo days from today to the moment the closure ends: 0 today,
  /// 1 tomorrow, and so on. The server computes it, so the phone never decides
  /// what "today" is.
  final int dayOffset;

  /// Reason in the active locale, empty when the vendor wrote none.
  String reason(String languageCode) =>
      languageCode == 'ar' ? reasonAr : reasonEn;

  /// The ending time as 'HH:MM', the shape [formatWallClock] reads.
  String get endsAt {
    final hour = endsLocal.hour.toString().padLeft(2, '0');
    final minute = endsLocal.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

/// A day, or a run of consecutive days, that opens and closes the same way.
class HoursLine {
  const HoursLine({
    required this.firstWeekday,
    required this.lastWeekday,
    required this.windows,
  });

  final int firstWeekday;
  final int lastWeekday;
  final List<OpeningWindow> windows;

  bool get isRange => firstWeekday != lastWeekday;
}

/// The week in the order the page reads it: Saturday first, because the week
/// starts on Saturday here. Walking in this order is what makes a run that
/// crosses Saturday and Sunday one run, without a merge that can lose the days
/// in between.
const List<int> weekOrder = [6, 0, 1, 2, 3, 4, 5];

/// Groups the week into lines, so a normal week reads in two or three lines
/// instead of seven: consecutive days whose windows are identical become one.
/// Days with no window break a run, so a label never covers a closed day.
List<HoursLine> hoursLines(List<OpeningWindow> week) {
  final byDay = <int, List<OpeningWindow>>{};
  for (final window in week) {
    (byDay[window.weekday] ??= <OpeningWindow>[]).add(window);
  }
  final lines = <HoursLine>[];
  for (final day in weekOrder) {
    final windows = byDay[day];
    if (windows == null || windows.isEmpty) continue;
    windows.sort((a, b) => a.opens.compareTo(b.opens));
    final signature = _signature(windows);
    final last = lines.isEmpty ? null : lines.last;
    final continuesRun =
        last != null &&
        _nextDay(last.lastWeekday) == day &&
        _signature(last.windows) == signature;
    if (continuesRun) {
      lines[lines.length - 1] = HoursLine(
        firstWeekday: last.firstWeekday,
        lastWeekday: day,
        windows: last.windows,
      );
    } else {
      lines.add(
        HoursLine(firstWeekday: day, lastWeekday: day, windows: windows),
      );
    }
  }
  // Friday and Saturday are neighbours in real time but sit at opposite ends
  // of the page's week, so a shop open only on those two days would read as
  // two lines. Only that exact pair merges; any other pair is not adjacent.
  if (lines.length == 2) {
    final first = lines.first;
    final last = lines.last;
    final onlyFridayAndSaturday =
        first.firstWeekday == 6 &&
        first.lastWeekday == 6 &&
        last.firstWeekday == 5 &&
        last.lastWeekday == 5 &&
        _signature(first.windows) == _signature(last.windows);
    if (onlyFridayAndSaturday) {
      lines[0] = HoursLine(
        firstWeekday: 5,
        lastWeekday: 6,
        windows: last.windows,
      );
      lines.removeLast();
    }
  }
  return lines;
}

/// The weekday after [day] in the order the page reads the week.
int _nextDay(int day) => weekOrder[(weekOrder.indexOf(day) + 1) % 7];

String _signature(List<OpeningWindow> windows) =>
    windows.map((w) => w.signature).join(',');

/// The wall clock moment a day starts, in the 'HH:MM' shape the server sends.
const String midnight = '00:00';

/// The week with each overnight window's tail carried onto the next day, as a
/// window that opens at midnight and closes when yesterday's window closed.
///
/// `vendor_is_open` (0034) reads yesterday's row for the same reason: a branch
/// open 20:00 to 02:00 is open at 00:30 the next day. Without the tail the page
/// names that day as closed and shows no hours for the window the customer is
/// standing in, while the Open pill says the shop is open.
List<OpeningWindow> weekWithOvernightTails(List<OpeningWindow> week) => [
  ...week,
  for (final window in week)
    if (window.closesAfterMidnight)
      OpeningWindow(
        weekday: _nextDay(window.weekday),
        opens: midnight,
        closes: window.closes,
      ),
];

/// The weekdays with no window at all, in week order. The page names them, so a
/// grouped run is never read as covering a day the shop is shut.
///
/// Pass the week from [weekWithOvernightTails]: a day that only carries
/// yesterday's tail is open in its first hours, so it is not a closed day.
List<int> closedWeekdays(List<OpeningWindow> week) {
  final open = {for (final window in week) window.weekday};
  return [
    for (final day in weekOrder)
      if (!open.contains(day)) day,
  ];
}

/// '09:00' as a 12-hour clock in the active language: '9:00 AM' or '9:00 ص'.
/// The markers come from the localization files, so this builds no words.
String formatWallClock(String hhmm, {required String am, required String pm}) {
  final parts = hhmm.split(':');
  if (parts.length != 2) return hhmm;
  final hour = int.tryParse(parts[0]);
  if (hour == null) return hhmm;
  final display = hour % 12 == 0 ? 12 : hour % 12;
  // joined, not interpolated: the space between the clock and its marker is
  // punctuation, so it is not a word that belongs in the localization files
  return ['$display:${parts[1]}', hour < 12 ? am : pm].join(' ');
}
