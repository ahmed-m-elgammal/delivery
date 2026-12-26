import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A switch has to say which state it is in (26 Dec 2026).
///
/// Material draws an off switch's thumb in the scheme's `outline`, and this
/// scheme's outline is the brand crimson because every field border is crimson
/// - so an off switch looked on, in the two notifications rows that have one
/// (settings, and the rider's own). The off state is stated in neutral colours
/// in the theme; the on state is the brand crimson it always was.
///
/// Two states the resolvers have to name themselves: the off pill needs an edge
/// darker than its own track (neutralTint on the background is 1.22:1, which
/// draws no boundary), and a disabled switch has to look disabled, because both
/// callers disable it while the write is in flight.
void main() {
  const off = <WidgetState>{};
  const on = {WidgetState.selected};

  test('the off switch is neutral, not brand', () {
    final theme = AppTheme.light().switchTheme;
    expect(theme.thumbColor!.resolve(off), AppColors.textSecondary);
    expect(theme.trackColor!.resolve(off), AppColors.neutralTint);
    // the off pill's edge is darker than its track: the track is 1.22:1 against
    // the background, so an outline in the track's own colour draws nothing
    expect(theme.trackOutlineColor!.resolve(off), AppColors.fieldBorder);
    expect(theme.trackOutlineColor!.resolve(off), isNot(AppColors.neutralTint));
  });

  test('the on switch stays the brand', () {
    final theme = AppTheme.light().switchTheme;
    expect(theme.thumbColor!.resolve(on), AppColors.onPrimary);
    expect(theme.trackColor!.resolve(on), AppColors.primary);
    expect(theme.trackOutlineColor!.resolve(on), Colors.transparent);
  });

  test('a disabled switch is drawn disabled, not live', () {
    final theme = AppTheme.light().switchTheme;
    const disabled = {WidgetState.disabled};
    const disabledOn = {WidgetState.disabled, WidgetState.selected};
    for (final states in [disabled, disabledOn]) {
      expect(theme.thumbColor!.resolve(states), isNot(theme.thumbColor!.resolve(off)));
      expect(theme.trackColor!.resolve(states), isNot(theme.trackColor!.resolve(off)));
      expect(theme.trackColor!.resolve(states), isNot(theme.trackColor!.resolve(on)));
      // and dimmed rather than repainted: the same hue, less of it
      expect(
        theme.thumbColor!.resolve(states)!.a,
        lessThan(theme.thumbColor!.resolve(off)!.a),
      );
    }
  });

  test('the two states cannot be confused by colour', () {
    final theme = AppTheme.light().switchTheme;
    final offTrack = theme.trackColor!.resolve(off);
    final onTrack = theme.trackColor!.resolve(on);
    expect(offTrack, isNot(onTrack));
  });
}
