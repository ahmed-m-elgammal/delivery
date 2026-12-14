# Launch image

The white Speed M mark, from `docs/design/logo/final/marketak_icon_foreground.png`
(the same glyph the adaptive icon's foreground layer and the splash screen use),
at 120, 240 and 360 px. `LaunchScreen.storyboard` centres it on the brand
crimson, so the launch window is the splash screen's own surface rather than a
white screen the app then covers.

Regenerate with the sizes above if the mark changes. Keep the background in the
storyboard in step with `AppColors.primary` (`#BE123C`).
