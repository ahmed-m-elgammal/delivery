import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A switch has to say which state it is in (26 Dec 2026).
///
/// Material draws an off switch's thumb in the scheme's `outline`, and this
/// scheme's outline is the brand crimson because every field border is crimson
/// - so an off switch looked on, on the checkout screen of all places. The off
/// state is stated in neutral colours in the theme; the on state is the brand
/// crimson it always was.
void main() {
  const off = <WidgetState>{};
  const on = {WidgetState.selected};

  test('the off switch is neutral, not brand', () {
    final theme = AppTheme.light().switchTheme;
    expect(theme.thumbColor!.resolve(off), AppColors.textSecondary);
    expect(theme.trackColor!.resolve(off), AppColors.neutralTint);
    expect(theme.trackOutlineColor!.resolve(off), AppColors.neutralTint);
  });

  test('the on switch stays the brand', () {
    final theme = AppTheme.light().switchTheme;
    expect(theme.thumbColor!.resolve(on), AppColors.onPrimary);
    expect(theme.trackColor!.resolve(on), AppColors.primary);
    expect(theme.trackOutlineColor!.resolve(on), Colors.transparent);
  });

  test('the two states cannot be confused by colour', () {
    final theme = AppTheme.light().switchTheme;
    final offTrack = theme.trackColor!.resolve(off);
    final onTrack = theme.trackColor!.resolve(on);
    expect(offTrack, isNot(onTrack));
  });
}
