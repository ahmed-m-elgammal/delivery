import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:orders/orders.dart';

/// The slot a scheduled order is for (0352), and the times the server says are
/// legal for this bag (0354).
///
/// Nothing here invents a time. The list comes from `schedule_slots`, so the
/// floor, the ceiling, the shop's hours and her capacity are the server's, and
/// the picker can only step inside them. When the call cannot be made the
/// honest state is that the customer cannot schedule right now - not a stepper
/// drawing numbers the phone made up.
class CheckoutSchedule extends ChangeNotifier {
  CheckoutSchedule({
    required this.source,
    required this.onChanged,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Who answers the times; null on a build with no backend, which therefore
  /// cannot schedule an order and does not pretend to.
  final ScheduleSlotSource? source;

  /// Called when the chosen slot changes, so the screen redraws the row.
  final VoidCallback onChanged;

  /// What decides whether a time is still a time. The app passes nothing and
  /// gets the wall clock; a preview or a test pins one, so the instant it draws
  /// and the instant it judges by are the same - the split between those two is
  /// what let a sheet draw 18:07 under a wheel whose taps were being refused for
  /// being in the past.
  final DateTime Function() _clock;

  /// The chosen slot, or null for an order placed for now.
  DateTime? get slot => _slot;
  DateTime? _slot;

  /// The times the server offered for this bag, earliest first.
  List<DateTime> get slots => _slots;
  List<DateTime> _slots = const [];

  bool get loading => _loading;
  bool _loading = false;

  /// The last read failed, or there is nothing to offer: the customer cannot
  /// schedule right now and the picker says so.
  bool get failed => _failed;
  bool _failed = false;

  /// The customer's chosen time was no longer on offer when the list was read
  /// again, so it was moved to the nearest legal one. The picker says so out
  /// loud rather than quietly showing a different time as if it were theirs.
  bool get moved => _moved;
  bool _moved = false;

  /// The cart came back from the device with a time that had already gone, so
  /// it was dropped rather than restored and the order reads "now" again. The
  /// row says so: a customer who picked 19:00 and finds the cart on "now" has
  /// to know it moved, or the food is cooked for a time they are not there for.
  bool get droppedOnRestore => _droppedOnRestore;
  bool _droppedOnRestore = false;

  /// The customer tapped a time that had gone while the sheet sat open. The
  /// tap is not swallowed: the times are read again and the sheet says so.
  bool get timeGone => _timeGone;
  bool _timeGone = false;

  /// The shops the last [load] asked about, so a tap that arrives too late can
  /// ask again without the sheet having to hand them back.
  List<String> _vendorIds = const [];

  /// True when the picker has something to draw.
  bool get canOffer => _slots.isNotEmpty;

  /// Asks the server which times this bag can have, for these shops.
  Future<void> load(List<String> vendorIds) async {
    _vendorIds = vendorIds;
    final source = this.source;
    if (source == null || vendorIds.isEmpty) {
      _slots = const [];
      _failed = true;
      _notify();
      return;
    }
    _loading = true;
    _failed = false;
    _notify();
    try {
      final slots = await source.scheduleSlots(vendorIds);
      _slots = slots;
      _failed = slots.isEmpty;
      _keepOrMove();
    } catch (_) {
      // a read that failed is not a list: the customer cannot schedule now
      _slots = const [];
      _failed = true;
    } finally {
      _loading = false;
      _notify();
    }
  }

  /// The picker's one write. A slot in the past is not a slot.
  void set(DateTime? slot) {
    if (slot == _slot) return;
    if (slot != null && !_isAfterNow(slot)) {
      // the sheet was open past the time that was tapped: say so, and read the
      // times again, rather than a tap that does nothing at all
      _timeGone = true;
      _notify();
      unawaited(load(_vendorIds));
      return;
    }
    _slot = slot;
    _moved = false;
    _timeGone = false;
    _droppedOnRestore = false;
    _notify();
  }

  /// Puts back the time the last launch saved, judged by the same rule a tap is
  /// judged by: a time that is not after the clock is not a time. Whether the
  /// server still offers it is the next [load]'s call, which keeps it, moves it
  /// and says so, or drops it when there is nothing to move to.
  /// [notify] is false for the restore the scheduling constructor does: nothing
  /// may notify while the object graph is still being built, because a listener
  /// may reach back into an object that is not assigned yet. The caller emits
  /// once it is whole. True when the time was restored or dropped, so that
  /// caller knows whether anything needs saying.
  bool restore(DateTime? slot, {bool notify = true}) {
    if (slot == null) return false;
    if (!_isAfterNow(slot)) {
      // dropped, not restored: the row reads "now" and the screen says the
      // time the customer picked has gone
      _droppedOnRestore = true;
      if (notify) _notify();
      return true;
    }
    _slot = slot;
    if (notify) _notify();
    return true;
  }

  /// The sheet closed: the "that time has gone" line was about that visit.
  void sheetClosed() {
    if (!_timeGone) return;
    _timeGone = false;
    _notify();
  }

  /// The one rule for whether a time is still a time, so a restored time and a
  /// tapped one cannot be judged differently.
  bool _isAfterNow(DateTime slot) => slot.isAfter(_clock());

  /// A placed order spends its slot: the next cart must not inherit it.
  void clear() {
    _slot = null;
    _moved = false;
    _timeGone = false;
    _droppedOnRestore = false;
  }

  /// The chosen time is still on offer, or it moves to the nearest one that is.
  ///
  /// This is what used to be a silent jump to the last slot in a seven-day list
  /// whenever the chosen one dropped out: the sheet drew it as the customer's
  /// own choice and the first tap of minus wrote a time a week away.
  void _keepOrMove() {
    final chosen = _slot;
    if (chosen == null || _slots.isEmpty) {
      if (chosen != null && _slots.isEmpty) _slot = null;
      return;
    }
    if (_slots.contains(chosen)) return;
    final next = _slots.firstWhere(
      (slot) => slot.isAfter(chosen),
      orElse: () => _slots.last,
    );
    _slot = next;
    _moved = true;
  }

  void _notify() {
    onChanged();
    notifyListeners();
  }
}
