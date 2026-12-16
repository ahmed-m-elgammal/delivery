# Store studio

The App Store and Play Store screenshots, as data you can edit in a browser.

Open `index.html` in Chrome. No build step, no server, no network: the screens,
the font and the mark are inlined so the page works from disk and can still
export.

## What is in here

| Path | What it is |
| --- | --- |
| `index.html`, `studio.css`, `app.js` | the page: previews, caption fields, theme controls, export |
| `compose.js` | the composition, drawn as SVG. One function, used by the page and by the exporter |
| `png.js` | writes 24-bit PNG bytes (both stores reject an alpha channel; a canvas only makes RGBA) |
| `data/shots.js` | the set: order, which screen, and the caption in each language |
| `data/theme.js` | colours, geometry, and the size presets |
| `data/assets.js` | the mark and the Cairo Bold font, as data URIs |
| `data/screens.js` | the app screens, as data URIs (generated, do not edit) |
| `screens/` | the PNGs the app's test harness wrote (input to `build-screens.mjs`) |
| `fonts/Cairo-Bold.woff2` | the caption face, OFL, in the repo so it renders the same offline everywhere |
| `export.mjs` | optional: exports the whole set from the command line |

## Edit a caption

Type in the box under a shot. English is the top box, Arabic the bottom one.

When you are happy, press **Download shots.js** and drop the file back over
`data/shots.js`. That file is the record; the page edits a copy in memory.

## Change the look

The right-hand panel edits the field colours, the phone size, how far the phone
bleeds off the bottom, and the headline size. **Download theme.js** writes those
back.

## Export

- **Export this size** exports every shot in the current size and language.
- **Export everything** exports every preset in both languages.

The browser may ask to allow multiple downloads; allow it. Files are named the
way the stores expect: `shot-01-home-en-iphone.png`,
`shot-01-home-ar-iphone.png`, and for the feature graphic
`feature-graphic-en.png`.

From the command line, with Chrome installed:

```
node export.mjs                # everything, into ../store/<preset>/<lang>/
node export.mjs iphone en      # one preset, one language
```

`export.mjs` drives this same page in headless Chrome, so it makes exactly what
the buttons make.

## The sizes

| Preset | Pixels | Screen set | Where it goes |
| --- | --- | --- | --- |
| `iphone` | 1290 x 2796 | `phone` | App Store, iPhone with Dynamic Island (large). Apple scales down |
| `ipad` | 2064 x 2752 | `tablet` | App Store, iPad 13-inch. Required because the app is universal |
| `play` | 1080 x 1920 | `android` | Play, phone, 9:16 |
| `feature` | 1024 x 500 | none | Play feature graphic. Required before Play will publish |

**Adding a preset needs screens to match.** The app's layout depends on the
device width, so a preset cannot borrow another device's screen: render the new
size first (below), then add the preset with **Add preset**.

## Where the screens come from

The screens are the real app, rendered by its own widget tree at each device
size, not mockups:

```
cd app && flutter test test/store_screens_test.dart   # writes screens/
cd studio && node build-screens.mjs                   # screens/ -> data/screens.js
```

A new device size is a new `Device(...)` in `app/test/store_screens_test.dart`.

## The one rule the studio enforces

App Store Guideline 2.3.7 rejects a listing that makes pricing claims in its
metadata. A banner at the top of the page turns amber and names the shot if any
caption contains a pricing word (free, discount, offer, deal, save, %, مجان,
خصم, عرض, تخفيض, أرخص), and `export.mjs` refuses to write files while one does.
That is the rule a later edit is most likely to break.

The same rule is why Home is rendered with no active promos: the fixture's promo
carousel carries "20% off delivery" and "Free delivery", which cannot appear in
the frame. See `docs/app-store/screenshots.md` for the rest of the copy rules.

The cart is shot with the fixture's whole basket, all seven products, for the
same reason. The longer list pushes the fee card, the promo row and the "Free
cancel" note below the fold, so the cart and checkout shots show items and
totals without the promo field in frame. Home is fixed by a state (no promos on
the fixture); the cart is fixed by the basket length, which is a real cart.
