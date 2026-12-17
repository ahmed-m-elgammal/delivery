
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';

/// The tap is resolved against the pins' own points, nearest first, never by
/// paint order.
///
/// The bug this replaces: every marker was a 120 x 52 box centred on its point
/// and took the tap across the whole box, so two shops near each other had
/// overlapping targets and the one drawn last won. A customer who tapped Crepe
/// Corner got Abu Auf's card, sixty metres away, with Abu Auf's real name and
/// real fee on it.
void main() {
  test('two pins three pixels apart: each tap opens its own shop', () {
    const pins = [
      TappablePin(id: 'crepe', at: Offset(100, 100)),
      TappablePin(id: 'abu-auf', at: Offset(103, 100)),
    ];

    expect(pinAtTap(pins: pins, tap: const Offset(100, 100)), 'crepe');
    expect(pinAtTap(pins: pins, tap: const Offset(103, 100)), 'abu-auf');
    // and one pixel either side of each dot still resolves to that dot
    expect(pinAtTap(pins: pins, tap: const Offset(101, 100)), 'crepe');
    expect(pinAtTap(pins: pins, tap: const Offset(102, 100)), 'abu-auf');
  });

  test('the nearest pin wins, whichever was drawn last', () {
    const pins = [
      TappablePin(id: 'far', at: Offset(0, 0)),
      TappablePin(id: 'near', at: Offset(20, 0)),
    ];
    expect(pinAtTap(pins: pins, tap: const Offset(15, 0)), 'near');
    expect(pinAtTap(pins: pins, tap: const Offset(2, 0)), 'far');
  });

  test('a tap away from every pin opens nothing', () {
    const pins = [TappablePin(id: 'shop', at: Offset(100, 100))];
    expect(pinAtTap(pins: pins, tap: const Offset(400, 400)), isNull);
    expect(
      pinAtTap(pins: pins, tap: const Offset(100, 130)),
      isNull,
      reason: 'beyond the radius is the map, not the shop',
    );
  });

  test('an empty map has nothing to open', () {
    expect(pinAtTap(pins: const [], tap: const Offset(10, 10)), isNull);
  });
}
