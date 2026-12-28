# The device walk: the last thing before a build reaches a phone

Two builds reached Ali broken while every lane was green. Green proves a change
compiles and its own tests pass. It does not prove the app opens a shop, puts an
item in a cart and places an order on a clean install, which is what a customer
does first.

So no build is published until it has been walked: `walk` in
`.github/workflows/android-apk.yml` installs the release APK on an Android
emulator, signs in to the **test** project as the seeded e2e customer, opens the
app, taps the seeded shop, adds an item, opens the cart, checks out, places an
order, and then asks the server whether that order is really there. `publish`
needs `walk`, so the `test-build-<sha>` release only exists for a commit whose
app was opened on a device.

## How it runs

- `tools/device_walk.sh APK OUT` is the walk. Every step names the words on the
  control it presses (`tools/ui_node.py` reads the accessibility tree and taps
  the middle of the matching node), and every step saves a screenshot and the
  hierarchy, so a failed run shows what the emulator saw rather than a stack
  trace from a tap that landed on nothing.
- The app's only ways in are Google, Apple and "explore as guest", and every
  cart entry sends a guest to sign-in, so an emulator has no way to sign in the
  way a customer does. `tools/walk_session.py` writes the session the app would
  have written itself - supabase_flutter's own key, `sb-<project-ref>-auth-token`
  in `FlutterSharedPreferences.xml` - for the seeded e2e customer, on a
  disposable emulator, and the app restores it at startup exactly as it restores
  a real one. No app code changes, nothing is written outside that emulator, and
  the tokens live in a scratch directory that is deleted and never uploaded.
- Fixtures are the e2e's own: `tools/seed_demo_menus.sh` and
  `tools/seed_order_e2e.sh`, the same ones the API walk uses, and they run on
  the test project only (`CYCLE_TEST_OK=yes`). `tools/cleanup_order_e2e.sh` runs
  even when the walk fails, and `tools/order_e2e_residue.sh --expect clean` is
  the gate afterwards: the walk fails if it leaves an order, a fixture or a
  visible demo shop behind. The demo shop is `is_test`, so it is off the
  customer list except for the minutes the walk has it switched on, and the
  cleanup puts it back.

## What it proves

- The release APK, built by the same job, installs on a clean Android 34 device
  and starts without a crash.
- The signed-in home list draws a real shop from the test project.
- The shop page draws its menu from the server.
- Adding an item works and offers the cart.
- The cart opens and offers checkout, with the customer's saved address.
- Placing the order succeeds, and the order the app placed exists on the server
  for that customer, with a part on it and not cancelled.

## What it cannot prove, and nobody should read it as proving

- **Google or Apple sign-in.** A CI emulator has no Google account, and Google
  refuses automated sign-ins. The session is injected; the sign-in flow itself
  is only ever proven by a person on a phone.
- **Push notifications.** No FCM delivery to an emulator.
- **The camera**: QR scanning and photo capture. The emulator camera is a
  synthetic image.
- **A real GPS fix**, and the map at a phone's resolution and memory.
- **Real payment rails.** Cash on delivery only; nothing here touches money.
- **Real OEM Android** (Samsung, Xiaomi, Oppo), their battery savers, their
  notification quirks, and how the app behaves after days of use.
- **Performance**: cold start time, jank, memory pressure.

Those need Ali's phone, and the walk does not replace that. It replaces the
class of break that shipped twice: a build that compiles, passes its tests, and
cannot be used.
