# App information (app level, not localized)

App Store Connect → **App Information** and **App Privacy**. These fields are set
once for the app, not per language.

## Identity

| Field | Value |
| --- | --- |
| Bundle ID | `com.jaylak.mobile` — must match `app/ios/Runner.xcodeproj/project.pbxproj` (lines 420, 602, 625) and `GoogleService-Info.plist`. It cannot change after the first upload. |
| SKU | `<PLACEHOLDER: Ali's internal SKU>` — internal only, letters, numbers, hyphens, periods and underscores, cannot start with a hyphen, period or underscore, and cannot change after the app is added |
| App name (localized) | see `listing-en.md` and `listing-ar.md` |
| Primary language | **English**. Both localizations are supplied, so this only decides the fallback for a storefront with no matching language. |
| Bundle display name on the device | `Marketak` (`Info.plist` `CFBundleDisplayName`) — independent of the App Store name |

## Privacy

| Field | Value |
| --- | --- |
| Privacy Policy URL | `<PLACEHOLDER: public URL of the English privacy policy>` — **required** for iOS |
| Privacy Choices URL | leave empty (there is no separate choices page; the policy's section 10 and the in-app Delete account cover it) |

The policy text to publish is already written and versioned in this repo:
`packages/legal/assets/legal/privacy.en.md` and `privacy.ar.md` (last updated
13 December 2026). Publishing those files as-is keeps the store link, the in-app
document and the App Privacy answers describing the same app. The audit's item 13
(a policy that described a wallet, card payments, camera use and home-screen
location) has been corrected in those files.

The App Privacy questionnaire answers are in `app-privacy.md`.

## Category

| Field | Value |
| --- | --- |
| Primary category | **Food & Drink** |
| Secondary category | **Shopping** |
| Subcategory | none (only Games and Stickers take one) |

Food & Drink is where this app's customers look, and where the comparable apps
sit: talabat is Food & Drink with Lifestyle secondary
(<https://apps.apple.com/us/app/talabat-food-grocery-more/id451001072>), and
Breadfast, the Egyptian grocery app, is Food & Drink and sits at number 2 in the
Egyptian Food & Drink chart
(<https://apps.apple.com/eg/app/breadfast-groceries-and-more/id1288436997>).
Apple's own definition of Shopping — "apps that support the purchase of consumer
goods … commerce, marketplace" — is why it is the secondary rather than the
primary. Guideline 2.3.5 lets Apple move the category if it disagrees; neither
choice here is off base.

## Age rating

App Store Connect → App Information → **Age Ratings**. The questionnaire is
answered in four blocks, then Apple computes a rating and offers an override.

### In-app controls

| Question | Answer | Why |
| --- | --- | --- |
| Parental Controls | No | No parental controls, no content filtering, no usage limits |
| Age Assurance | No | No age check, no declared-age API, no document verification |

### Capabilities

| Question | Answer | Why |
| --- | --- | --- |
| Unrestricted Web Access | No | No browser and no embedded web view. Call and WhatsApp open the phone's own apps, outside Marketak. |
| User-Generated Content | No | No reviews, ratings, comments, photos or uploads. Menus and photos are supplied by the shops, not by users. |
| Social Media | No | Nothing is redistributed, amplified or fed to other users |
| Social Media Disabled for Users Under 13 | No | Follows from the line above: there is no social media to disable |
| Messaging and Chat | No | No in-app messaging of any kind. The Call button opens the dialer and the WhatsApp button opens WhatsApp with a prefilled message; both are outside the app. |
| Shared Location | **Yes** | The delivery address and the map pin the customer places are shown to the rider carrying that order, and to the shop, so the order can be delivered. That is real-world location shared with another person, one order at a time. Answering Yes changes nothing about the rating (Shared Location is listed under 4+). |
| Advertising | No | No ads of any kind, first or third party |

### Mature themes, medical, sexuality, violence, chance

Every question in these blocks is **None** / **No**: no profanity, no horror, no
alcohol, tobacco or drug references, no dating, no medical or treatment
information, no health or wellness topics, no sexual content or nudity, no
violence, no weapons, no gambling, no simulated gambling, no contests, no loot
boxes.

One of those needs Ali's word before it is answered. **Alcohol, Tobacco, or Drug
Use or References** is answered None only if the launch catalog carries no
alcohol, tobacco or vaping items. The catalog is database rows, not code, and
nothing in the repo filters them (audit S5). `placeholders.md` carries this as a
confirmation. If a supermarket lists cigarettes, the honest answer becomes
Infrequent, which still computes to 9+ at most.

### Resulting rating, and the override

The answers above compute to **4+**.

Set **Override to Higher Age Rating: 18+**, because the app's own terms require it:
`packages/legal/assets/legal/terms.en.md:23` — "You must be at least 18 years of
age and legally capable of entering into binding contracts to create an account
and use the Service" — and policy section 12 says the same. Apple's instructions
are explicit: "If your app has a EULA with minimum age requirements that exceed
the rating that Apple calculated, you must override to a rating that adheres to
the requirements."

The cost of that override is real: an 18+ rating keeps the app away from
teen and child accounts. The alternative is a legal decision, not a listing one:
lower the terms' minimum age to 13 and the 4+ computed rating can stand. It is
Ali's call; `placeholders.md` lists it.

| Field | Value |
| --- | --- |
| Made for Kids | No |
| Age Suitability URL | leave empty (no dedicated age-suitability page) |

## Compliance

| Field | Value |
| --- | --- |
| Content Rights | **Yes, the app contains third-party content.** Menus, prices and shop photos come from the shops; the map is drawn from OpenStreetMap data under ODbL with the credit in `packages/location/lib/src/presentation/map_credit.dart`; fonts are Noto under the OFL, shipped with their licences. What has to exist behind this answer: written permission from each launch shop to use its name, menu and photos. That is a business document, not a repo file. |
| License Agreement | Apple's standard EULA. The app's own Terms of Service are bundled and reachable in-app from the footer of the Profile screen and of Settings (small text links under the account, `packages/settings/lib/src/presentation/widgets/settings_footer.dart`), and they carry the 18+ term the rating override rests on. |
| Export compliance (`ITSAppUsesNonExemptEncryption`) | **No** — the app uses HTTPS/TLS only, which is exempt. `app/ios/Runner/Info.plist` already carries `ITSAppUsesNonExemptEncryption = false` (#615), so App Store Connect will not ask the question on every upload. |
| DSA trader status | Only asked if the app is distributed in the EU. Availability is Egypt only for v1 (see below), so it does not arise. |

## Version and release

| Field | Value |
| --- | --- |
| Version number | `1.0.0`. `app/pubspec.yaml` says `version: 1.0.0+4`, and `CFBundleShortVersionString` comes from `FLUTTER_BUILD_NAME`, so the number in App Store Connect and the number in the binary are the same. The build number has to keep going up. |
| Build number | `1`, and it must increase with every upload |
| Version release | **Manually release this version.** The launch is Ali's to time, and a manual release leaves the version sitting in Pending Developer Release until he presses the button. |
| Phased release | Not for 1.0 |
| Reset overview rating | No |

## Availability

Recommended for 1.0: **Egypt only**. The service area is one city, El Arish, and
a customer outside Egypt cannot receive an order. Egypt-only availability also
keeps the EU's Digital Services Act trader declaration, the Korean GRAC rating and
the China ICP filing out of the submission. Widening the storefronts is a later
decision, and it is reversible at any time.

## Price

No charge to download, and there is nothing to buy inside the app: no in-app
purchases, no subscriptions, no wallet. This is the App Store Connect price tier
selection, not metadata copy — no pricing word appears in any listing text or
screenshot overlay in this folder (guideline 2.3.7).
