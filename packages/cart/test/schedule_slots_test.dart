import 'package:cart/src/presentation/schedule_slots.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('scheduleSlots', () {
    test('the first slot is the floor rounded up to the half hour', () {
      final now = DateTime(2026, 12, 26, 18, 7);
      final slots = scheduleSlots(now: now);

      // 18:07 + 30 minutes is 18:37, which rounds up to 19:00
      expect(slots.first, DateTime(2026, 12, 26, 19, 0));
    });

    test('a slot exactly on the floor is kept as it is', () {
      final now = DateTime(2026, 12, 26, 18, 0);
      final slots = scheduleSlots(now: now);

      expect(slots.first, DateTime(2026, 12, 26, 18, 30));
    });

    test('every slot is on the half hour and in order', () {
      final slots = scheduleSlots(now: DateTime(2026, 12, 26, 9, 3));

      expect(slots, isNotEmpty);
      for (final slot in slots) {
        expect(slot.minute % 30, 0);
        expect(slot.second, 0);
      }
      for (var i = 1; i < slots.length; i++) {
        expect(slots[i].difference(slots[i - 1]), const Duration(minutes: 30));
      }
    });

    test('nothing is offered past the window', () {
      final now = DateTime(2026, 12, 26, 18, 0);
      final slots = scheduleSlots(now: now, within: const Duration(hours: 2));

      expect(slots.last.isAfter(now.add(const Duration(hours: 2))), isFalse);
      expect(slots, hasLength(4));
    });

    test('a later floor moves the first slot', () {
      final now = DateTime(2026, 12, 26, 18, 0);
      final slots = scheduleSlots(
        now: now,
        floor: const Duration(hours: 2),
      );

      expect(slots.first, DateTime(2026, 12, 26, 20, 0));
    });
  });
}
