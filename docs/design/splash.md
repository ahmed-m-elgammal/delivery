# Splash

Ali picked this one on 26 Dec 2026: the drawn rider, style one (friendly 3D
cartoon), on the cream ground. He does not want a photographed or rendered
person, so the rider stays a drawing.

## The picture

- `app/assets/splash/splash_rider.png`, 1080x2340, cream ground, **no words in
  the pixels**. Both languages read the same art.
- The rider is our own character: crimson cap and polo, cream and crimson
  scooter, box on the back. It is not a copy of any other app's rider, and it
  carries no other company's mark.
- The M on the cap and on the box is Ali's own asset
  (`packages/shared_ui/assets/brand/marketak_mark.png`), composited onto the
  drawn panels. It is never redrawn, restyled or replaced.
- No cutlery icon, no burger, no skyline: those belong to the reference, not to
  us.

## The words

Live text, never baked into the art, so Arabic is Arabic and not a mirrored
English line. Strings live in `app/lib/l10n/app_en.arb` and `app_ar.arb`:

| key | English | Arabic |
| --- | --- | --- |
| `splashHeadlineLead` | `Your ` | (empty: the Arabic first line is the accent word alone) |
| `splashHeadlineAccent` | `market,` | `ماركتك` |
| `splashHeadlineTail` | `at your door.` | `عند بابك` |
| `splashSubtitle` | `Food, groceries and more, in minutes` | `أكل، بقالة وأكثر، في دقائق` |

The accent word is `AppColors.primary`; the rest is `AppColors.textPrimary`,
the subtitle `AppColors.textSecondary`. Copy is centred over the clear band the
art leaves above the cap, set in Cairo Bold (the wordmark face) at the theme's
`displaySmall` and `bodyLarge` sizes.

## Where it is drawn

Three surfaces, one picture, so the hand-off never jumps:

1. **Android** `drawable/launch_background.xml` paints the cream
   `@color/launch_background` and nothing else. It used to draw
   `launch_art.webp` per density (360dp wide at each bucket scale) so the rider
   was on screen before the engine started, but a bitmap drawable has no
   aspect-preserving scale: the OS drew the art narrower than a 393-412dp phone
   (ground showing down each side) or, with `fill_horizontal`, 14% wider, while
   the Flutter splash draws the same picture at the screen width with
   `BoxFit.cover`. The rider grew when the first frame landed. Re-cutting the
   art wider is not possible from a 1080x2340 source whose subject reaches its
   own edges at the bottom. So the OS paints the ground and Flutter draws the
   art; same colour, so it reads as the art arriving. No text: the OS window
   cannot lay out type.
2. **iOS** `LaunchImage` at 1x/2x/3x, pinned to the bottom and full width in
   `LaunchScreen.storyboard`, cream background. No text, same reason.
3. **Flutter** `SplashScreen`: the art full-bleed (cover, bottom-anchored) with
   the copy as widgets. On a tablet the art scales to the height and the copy
   follows the art's width, per `AppLayout`'s wide-screen rule.

The rider is anchored to the bottom on all three, so the cap sits at the same
height before and after the first Flutter frame; only the words appear.

## Why the words are not on the native screens

A launch window and a launch storyboard draw a picture, not a paragraph. Baking
the headline into the PNG would give Arabic users an English splash and would
make the words uneditable. So the native screens carry the picture alone and
Flutter adds the copy a few hundred milliseconds later.
