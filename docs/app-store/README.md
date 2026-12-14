# App Store submission: Marketak (iOS)

Everything App Store Connect asks for, in the order it asks for it, written to
be pasted field by field. One file per part of the submission; the field name in
each heading is the field name in App Store Connect.

| File | What it holds | State |
| --- | --- | --- |
| `review-notes.md` | App Review Information: contact, sign-in answer, demo account answer, and the Notes text for Review | Notes written; contact details and the rider route need Ali |
| `app-information.md` | App-level fields: privacy policy URL, category, age rating answers, content rights, copyright, primary language, availability, version | Answers written; URLs and legal entity need Ali |
| `listing-en.md` | English listing: name, subtitle, keywords, description, promotional text, what's new, support and marketing URLs | Written |
| `listing-ar.md` | Arabic listing, the same fields | Written |
| `app-privacy.md` | App Privacy questionnaire answers, mapped to the code and to the in-app policy, plus what the privacy manifest must declare | Answers written; the manifest is in the app since #617 |
| `screenshots.md` | Screenshot plan: required sizes for a universal app, the shot list in both languages, the overlay copy, and the strings that must not appear | Written; the shots themselves are not taken |
| `placeholders.md` | Every value Ali has to supply, in one list, with where it is used | Open |

Written against `main` at `0292ea56`, and against the static audit in
`marketak-appstore-audit-37a5969c.md` (which describes commit `03258e1`). Where
the audit and the code disagree today, the code wins and this folder says so.

## Where each field lives

| App Store Connect field | File |
| --- | --- |
| App Information → Name, Subtitle (per language) | `listing-en.md`, `listing-ar.md` |
| App Information → Privacy Policy URL, Category, Age Rating, Content Rights, License Agreement, Primary Language | `app-information.md` |
| App Information → Bundle ID, SKU, version, availability, export compliance | `app-information.md` |
| App Privacy → all questions | `app-privacy.md` |
| Version → Description, Keywords, Promotional Text, Support URL, Marketing URL, What's New | `listing-en.md`, `listing-ar.md` |
| Version → Screenshots | `screenshots.md` |
| App Review Information → contact, Sign-in required, demo account, Notes | `review-notes.md` |
| Anything still missing | `placeholders.md` |

## The rules this copy follows

1. **No pricing words in metadata or screenshot copy** (guideline 2.3.7: metadata
   "should not include prices, terms, or descriptions that are not specific to
   the metadata type"). No "free", no "discount", no amount, no "cheapest", in
   either language. The in-app string `freeCancelNote` ("Free cancel for 5
   minutes, or until the vendor accepts.", `packages/cart/lib/l10n/cart_en.arb:59`)
   must not be in frame in any screenshot. `screenshots.md` carries the exact
   check.
2. **Nothing is claimed that the app does not do.** Every feature in the listing
   copy is traced to code in the file that uses it. Scheduled orders, weight
   items, ratings, a live rider map and online payment are all in the spec and
   are **not** built, so none of them appears in any copy here.
3. **No invented URL, address, phone number or password.** Every value Ali has to
   supply is written as `<PLACEHOLDER: what it is>` and collected in
   `placeholders.md`.
4. **No credential in this repo.** There is no demo password, because there is no
   password sign-in at all.

## Order of work

Metadata can be typed into App Store Connect before a build exists, but nothing
can be submitted until the first five steps are done. These are not documentation
problems and this folder cannot fix them:

1. Apple Developer Program, team id, App Store provisioning profile, App Store
   Connect app record (audit P1).
2. One build. #615 landed the lane and it takes the team from the repository
   variables; the build itself still has to succeed end to end.
3. The privacy manifest reconciled (see `app-privacy.md`) and settled by
   inspecting the built IPA (audit P25).
4. Host the privacy policy and terms at public URLs, then fill the placeholders
   in `app-information.md` and the listing files.
5. Answer the rider-side question in `review-notes.md`: a route App Review can
   follow into the rider side, which needs Ali's decision.

Then: listing copy, screenshots, App Privacy, age rating, submit.

## What the audit lists that is already fixed on main

The audit is a snapshot of `03258e1`. Four of its findings no longer hold, so
nobody should spend a day on them again:

- **L2, "the policy is only reachable from the login footer."** Fixed. Profile
  and Settings end in a footer with Terms of Service and Privacy Policy rows
  (`packages/settings/lib/src/presentation/widgets/settings_footer.dart`, wired at
  `settings_screen.dart:342` and from `home_wiring.dart`), and a guest's home
  carries the same footer under its sign-in prompt.
- **L6, "the pre-permission screen asks for the grant and offers an escape."**
  Fixed. The sheet's only button is "Continue" (`pushPromptAllow`), its body says
  what notifications are for and that the setting can be changed later, and the
  system prompt follows.
- **Fix list item 12, `LSApplicationQueriesSchemes` for `whatsapp`.** Resolved,
  and not by adding the scheme: `Info.plist` declares `tel` and `https`, because
  every WhatsApp link in the app is an `https://wa.me` URL and nothing queries
  `whatsapp://`. Adding it would have declared a scheme the app never opens.
- **Fix list item 13, a policy describing a wallet, card payments, camera use and
  home-screen location.** Fixed in `privacy.en.md` / `privacy.ar.md` (13 December
  2026). The policy now describes this app: cash only, no card, no camera, and
  location read only when the customer taps "use my current location".
- **L7, "account deletion does not delete the account."** Fixed in PR #616, which
  merged while this folder was being written. A `delete-account` edge function
  anonymises the profile and then removes the `auth.users` login
  (`supabase/migrations/0174_account_deletion_removes_login.sql`); the anonymised
  profile row itself stays, and signing up again with the same number opens a new
  account. The review notes describe the deletion as it behaves, and policy
  section 11 states what it does.

P25 is answered too: #617 added the app-level privacy manifest, and the two
entries it was missing are in. #615 answered the code items this folder had
listed for Ali: the lane takes the team from repository variables and needs no
`Podfile`, because every plugin is a Swift Package, and
`ITSAppUsesNonExemptEncryption` is now `false` in `Info.plist`.

Still open, and listed below: P1, P19.

## What this folder cannot make true

Each of these is a real submission risk that better copy cannot remove. They are
listed here so nobody reads the notes as a fix:

- **Nothing here waits on the manifest any more** (audit P25). It declares the
  same nine data types this label does; the two that #617 lacked (Other User
  Content, User ID) were added, and Customer Support came out of the label
  because the app sends no support data. `app-privacy.md` carries the sending
  code behind each call.
- **No signed build exists yet** (audit P1). #615 landed a lane that can take
  the team from variables, but the team, the provisioning profile and the App
  Store Connect record are still Ali's to create, and no build has succeeded
  yet.
- **The rider side is behind an operator approval** (2.5.19 / 2.3.1). The notes
  disclose it, but a reviewer can only reach it if Ali arranges a route.
- **Shorebird's patch policy allows new screens and business logic**
  (`docs/ota-updates.md`, audit P19). The notes' update paragraph may only be
  pasted after that policy is narrowed to fixes.
- **No signed build, no team, the iOS release lane is off** (audit P1).
- **iPad is untested** while `TARGETED_DEVICE_FAMILY = "1,2"` (audit P6), and the
  iPad screenshots are required.
- **Sign in with Apple is Supabase web OAuth with a drawn Apple glyph**, not
  `ASAuthorizationAppleIDButton` (audit D2, `apple_logo.dart`,
  `supabase_auth_gateway.dart`). No copy here calls it a native Apple button.
- **"What's New" cannot be filled for a first version.** App Store Connect does
  not offer the field on 1.0. `listing-en.md` says so and carries a template for
  the first update.
