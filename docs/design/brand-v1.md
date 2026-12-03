# Marketak brand v1

Direction from Ali (3 Dec 2026): sky color family, any shade of blue allowed, every
text-on-color combination must pass WCAG contrast so text is always easy to read,
no emojis as icons (use a real icon set), light mode only for now (dark mode skipped),
logo is a surprise ("you make the logo").

## Logo

Three options, each as an app icon plus English (`Marketak`) and Arabic (`ماركتك`)
horizontal lockups. Wordmarks are set in **Cairo Bold** (OFL, in `fonts/`), one family
covering both scripts, outlined to paths so the SVGs render identically everywhere.
All marks use the brand sky gradient (`accent #38BDF8` to `primary #0369A1`).

![comparison](logo/previews/comparison.png)

- **Option A - The Awning** ([sheet](logo/previews/sheet_option_a.png)) - a market
  stall: canopy, posts, counter. The most literal reading of "market" (souq stall),
  and the strongest at small sizes: the white silhouette stays readable down to 48px
  inside its badge.
- **Option B - Pin Basket** ([sheet](logo/previews/sheet_option_b.png)) - a delivery
  pin holding a market basket. Says "market delivered to you"; the basket detail is
  lost below ~96px but the pin silhouette stays distinctive.
- **Option C - M Bag** ([sheet](logo/previews/sheet_option_c.png)) - a shopping bag
  whose twin handles draw the letter "m" for Marketak. The most ownable monogram,
  but the handles blur at 48px.
- **Option D - Speed M** ([sheet](logo/previews/sheet_option_d.png)) - a forward-leaning
  M monogram with motion lines and two cart wheels under the legs: the concept from
  Ali's reference logo, rebuilt flat and modern (no gloss or bevel) in the token
  palette. Crisp at 48px. Speed lines trail to the left (motion reads left-to-right,
  matching the Latin M); the same icon is kept in RTL contexts.

**Recommendation: Option D.** It is the concept Ali reached for himself, cleaned up:
the M ties to the name, the motion lines say delivery, the wheels give the cart cue,
and it stays legible at 48px. Option A remains the strong alternative if Ali prefers
the most literal "market" read. Assets: `logo/option_{a,b,c,d}_{icon,en,ar}.{svg,png}`.
Regenerate with `logo/build_logos.py`, review sheets with `logo/build_sheets.py`
(both are design tooling, not CI; need `pip install cairosvg uharfbuzz fonttools Pillow`).

## Color palette

Sky/blue family, light mode only. Source of truth: `tokens.json`.
Every token verified against WCAG 2.2 AA by `tools/check_contrast.py`, which runs
in CI and fails the build if any declared pair breaks the rule
(4.5:1 body text, 3:1 large text, icons and control boundaries).

| Token | Hex | Use |
| --- | --- | --- |
| primary | #0369A1 | buttons, links, active states (white text, 5.9:1) |
| primaryDeep | #075985 | pressed/hover, accent headings |
| primarySoft | #E0F2FE | selected containers, chips |
| accent | #38BDF8 | decorative only (gradients), never text or a lone control cue |
| background | #F0F9FF | app background |
| surface | #FFFFFF | cards, sheets |
| surfaceAlt | #E0F2FE | inset surfaces, banners |
| controlBorder | #0284C7 | focused/selected control borders (WCAG 1.4.11, 4.1:1) |
| textPrimary | #082F49 | body and headings (13.9:1 on surface) |
| textSecondary | #41586D | captions, hints (7.4:1 on surface) |
| success / warning / error | #15803D / #92400E / #B3261E | status fills with white text |
| *Soft companions | green/amber/red containers | status banners, all AA-checked |

Current contrast run: **all 28 declared pairs pass AA** (worst pair: controlBorder
on background at 3.84:1 against a 3.0 requirement).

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

Wordmark: Cairo Bold (both scripts). Suggested UI font: Cairo for Arabic and
English UI text so app and wordmark feel like one family (decision for Ali).

## Deferred

- Dark mode: skipped by Ali for now. When it comes back, add a dark token set to
  `tokens.json` and extend the contrast check to it.
- Store listing artwork and adaptive icon masks: after Ali picks a logo option.
