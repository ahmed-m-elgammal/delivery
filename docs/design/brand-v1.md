# Marketak brand v2 (red)

Direction from Ali (3 Dec 2026, Telegram 52111229): the earlier blue is out for the
logo and the app; the brand is **red-accent** instead. To stay distinct from
Talabat's orange-red we use a **deeper crimson** (rose family). Every text-on-color
combination must pass WCAG contrast, no emojis as icons, light mode only
(dark mode skipped for now). v1 explored sky/blue; v1's palette was rejected by Ali
and is kept only in git history.

## Logo

Four options, each as an app icon plus English (`Marketak`) and Arabic (`ماركتك`)
horizontal lockups. Wordmarks are set in **Cairo Bold** (OFL, in `fonts/`), one family
covering both scripts, outlined to paths so the SVGs render identically everywhere.
All marks use the brand crimson gradient (`accent #F43F5E` to `primary #BE123C`).

![comparison](logo/previews/comparison.png)

- **Option A - The Awning** ([sheet](logo/previews/sheet_option_a.png)) - a market
  stall: canopy, posts, counter. The most literal reading of "market" (souq stall),
  strong at small sizes.
- **Option B - Pin Basket** ([sheet](logo/previews/sheet_option_b.png)) - a delivery
  pin holding a market basket. Says "market delivered to you"; the basket detail is
  lost below ~96px but the pin silhouette stays distinctive.
- **Option C - M Bag** ([sheet](logo/previews/sheet_option_c.png)) - a shopping bag
  whose twin handles draw the letter "m" for Marketak. The most ownable monogram,
  but the handles blur at 48px.
- **Option D - Speed M** ([sheet](logo/previews/sheet_option_d.png)) - a forward-leaning
  M monogram with motion lines and two cart wheels under the legs: the concept from
  Ali's reference logo, rebuilt flat and modern (no gloss or bevel). Crisp at 48px.
  Speed lines trail to the left (motion reads left-to-right, matching the Latin M);
  the same icon is kept in RTL contexts.

**Decision (FINAL, Ali 3 Dec 2026, Telegram 52116946): Option D - Speed M, on the
crimson palette.** Options A, B and C are kept for history only. The final master
artwork lives in `logo/final/`: app icon SVG + PNGs (1024/512/192/96/48), English
and Arabic lockups, and an Android adaptive-icon foreground/background pair
(`logo/final_assets.py` regenerates it). Store listing assets are deferred to
store submission time. Option sources: `logo/option_{a,b,c,d}_{icon,en,ar}.{svg,png}`.
Regenerate with `logo/build_logos.py`, review sheets with `logo/build_sheets.py`
(both are design tooling, not CI; need `pip install cairosvg uharfbuzz fonttools Pillow`).

## Color palette

Crimson accents on a clean warm-light base, light mode only.
Source of truth: `tokens.json`. Every token verified against WCAG 2.2 AA by
`tools/check_contrast.py`, which runs in CI and fails the build if any declared
pair breaks the rule (4.5:1 body text, 3:1 large text, icons and control boundaries).

| Token | Hex | Use |
| --- | --- | --- |
| primary | #BE123C | crimson primary: buttons, links, active states (white text, 6.3:1) |
| primaryDeep | #9F1239 | pressed/hover, accent headings |
| primarySoft | #FFE4E6 | selected containers, chips |
| accent | #F43F5E | decorative only (gradients), never text or a lone control cue |
| background | #FAF6F5 | app background, warm light base |
| surface | #FFFFFF | cards, sheets |
| surfaceAlt | #FFE4E6 | inset surfaces, banners |
| controlBorder | #E11D48 | focused/selected control borders (WCAG 1.4.11, 4.7:1) |
| textPrimary | #1C1917 | body and headings (17.5:1 on surface) |
| textSecondary | #57534E | captions, hints (7.6:1 on surface) |
| success / warning / error | #15803D / #92400E / #B3261E | status fills with white text |
| *Soft companions | green/amber/red containers | status banners, all AA-checked |

Current contrast run: **all 28 declared pairs pass AA** (worst pair: controlBorder
on background at 4.38:1 against a 3.0 requirement). Error stays Material red
(#B3261E): close to the brand crimson, but error always appears with an icon and
localized text, never color alone.

Flutter consumption: `dart/app_colors_tokens.dart` is a drop-in `AppColors`
replacement for `packages/core/lib/src/theme/app_theme.dart`. Note for whoever
applies it: the shared_ui golden PNGs were shot with the placeholder green, so
regenerate goldens in the same PR that swaps the palette.

## Icons

No emojis as icons, anywhere. The icon set is **Material Symbols Rounded**:
matches the Material 3 theme, has RTL-mirroring variants, and is available in
Flutter (`Icons.*_rounded`) and for the web dashboards (Google Fonts SVGs).
`tools/check_emoji_icons.py` runs in CI and fails on emoji in Dart/TS UI code.

## Typography

Wordmark: Cairo Bold (both scripts). The UI family is the same Cairo (OFL,
`app/assets/fonts`, weights 400/500/700), for Arabic and English in the app and
self-hosted on the web dashboards, so a screen and the wordmark above it read
as one family. It replaces the platform default the app used to inherit, which
was Roboto on Android with Arabic left to the device's own fallback.

The map is the exception: its labels are drawn by vector_tile_renderer under
the families its style JSON names ("Noto Sans Regular" and "Noto Sans Arabic
Regular"), not under the theme's family, so map labels do not change.

## References

Ali sent two concept images (3 Dec 2026), saved under `references/` with notes: a
red splash concept (radial glow, grocery bag) and a blue login concept kept for its
layout and bilingual tagline ideas only - the brand stays crimson.

## Deferred

- Dark mode: skipped by Ali for now. When it comes back, add a dark token set to
  `tokens.json` and extend the contrast check to it.
- Store listing artwork: at store submission time (adaptive icon foreground and
  background are already in `logo/final/`).
