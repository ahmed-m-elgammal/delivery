# App Privacy answers

App Store Connect → **App Privacy**. These answers are not localized; they appear
on every storefront.

The questionnaire has three parts: whether the app collects data, whether any of
it is used for tracking, and then one entry per data type.

## The three headline answers

| Question | Answer |
| --- | --- |
| Do you or your third-party partners collect data from this app? | **Yes** |
| Do you use data for tracking? | **No** |
| Data used to track you | none |

**No tracking, and it is not a close call.** The app carries no advertising
identifier, no attribution SDK and no third-party analytics; Firebase Analytics is
switched off in `GoogleService-Info.plist`, and there is no ATT prompt because
there is nothing to prompt for (5.1.2(i)). Policy section 14 says the same in the
customer's words.

## Data types

Every row is "collected": transmitted off the device and kept beyond the request
that carried it. "Linked" means tied to the account: nine of the ten rows are,
because they exist to deliver an order to a person. Crash Data is the exception:
it carries no account identifier.

| Data type | Linked | Tracking | Purpose | What it is in this app | Policy |
| --- | --- | --- | --- | --- | --- |
| Contact Info → **Name** | Yes | No | App Functionality | The name Apple or Google returns at sign-in, editable in the profile | §2 |
| Contact Info → **Email Address** | Yes | No | App Functionality | The address the identity provider returns; shown on the profile, never used for marketing | §2 |
| Contact Info → **Phone Number** | Yes | No | App Functionality | The mobile number the customer types, and the contact number on each saved address; the rider calls it | §2, §6 |
| Contact Info → **Physical Address** | Yes | No | App Functionality | Saved delivery addresses: label, address text, floor, flat, landmark, note | §2, §9 |
| Location → **Precise Location** | Yes | No | App Functionality | The map pin of a delivery address, and the device position read once when the customer taps "use my current location" | §2, §4 |
| User Content → **Other User Content** | Yes | No | App Functionality | The order note, and the note and landmark on an address | §2 |
| Purchases → **Purchase History** | Yes | No | App Functionality | Orders, their items, totals and status history | §2, §9 |
| Identifiers → **User ID** | Yes | No | App Functionality | The account id, and the Apple or Google subject behind it | §2 |
| Identifiers → **Device ID** | Yes | No | App Functionality | The Firebase Cloud Messaging token registered for the phone, so a status change can reach it | §2, §5 |
| Diagnostics → **Crash Data** | No | No | App Functionality | Crash reports: the stack trace, device model, and OS and app version from an uncaught error in a release build. No name, phone, address, order text or account id goes with it | §2 |

### Data types that are not collected, and why

| Data type | Answer | Why |
| --- | --- | --- |
| Financial Info (all) | Not collected | Cash only. No card, no bank, no wallet, no in-app purchase. There is no payment code in the app at all. |
| Health & Fitness | Not collected | No health features, no HealthKit |
| Contacts | Not collected | No contacts API is linked or called |
| Photos or Videos, Audio Data | Not collected | No camera, no picker, no microphone. `Info.plist` carries no camera, photo or microphone usage string, which matches the code. |
| Browsing History | Not collected | No browser and no web view |
| User Content → **Customer Support** | Not collected by the app | The Help controls build a `tel:` or `https://wa.me` link and hand it to the phone's dialler or to WhatsApp (`packages/help/lib/src/domain/support_contacts.dart`, opened through `url_launcher`). The app composes the message text locally and sends nothing itself, so there is no support data for it to declare. What the customer then sends is theirs, in WhatsApp, under WhatsApp's terms. An in-app support form, or a support request posted to the backend, would put this entry back. |
| Search History | Not collected | The search text is sent to answer that one search and is not stored, not shown back and not used to build a profile. **Check before submitting:** if the Supabase project keeps statement logs long enough to read a query back, declare Search History instead; the answer follows the retention, not the intent. |
| Diagnostics → **Performance Data** and **Other Diagnostic Data** | Not collected | No performance data and no usage log are sent. Crash data is the exception and is in the collected table above: release-build crashes only. |
| Usage Data (product interaction, advertising data, other) | Not collected | No event logging. The cart, the language and the notification switch stay on the phone. |
| Sensitive Info | Not collected | Nothing of the kind is asked for or stored |
| Surroundings, Body | Not collected | No AR, no motion or hand tracking |

## Third-party partners, and what they collect

App privacy answers must cover the SDKs in the binary, not just the app's own
code. What is in this build:

| Partner | Why | What it means for the label |
| --- | --- | --- |
| **Supabase** | database, sign-in, the orders and catalog functions | Everything in the table above lands here. It is the app's own backend, so it is already described by these answers. |
| **Firebase Cloud Messaging** (Google) | order status pushes | The FCM installation and token are the **Device ID** row. Firebase Analytics is switched off and Firebase Performance is not enabled (`GoogleService-Info.plist`). |
| **Firebase Crashlytics** (Google) | crash reports, release builds only | The **Crash Data** row. The report is the stack trace and the device and app versions, with no account id, name, phone, address or order text (`docs/crashlytics.md`, decisions D1–D3). |
| **Sign in with Apple** (Apple) | sign-in | Returns the name and email in the first two rows. Apple's own handling is Apple's to declare, not this app's. |
| **Google Sign-In** | the alternative sign-in | Returns the same name and email. Its SDK ships its own privacy manifest, which declares the data it collects. |
| **No one else** | | No ad network, no attribution SDK, no map provider (the map is drawn from tiles Marketak serves itself), no analytics |

## Google Play Data safety

The Play Console form is filled from these same answers. Where Play asks
something App Store Connect does not:

| Question | Answer |
| --- | --- |
| Does the app collect or share data? | Yes, it collects; nothing is shared with third parties for their own use |
| Is data encrypted in transit? | Yes, over TLS |
| Can users ask for their data to be deleted? | Yes: Delete account in Profile, or privacy@marketak.com |
| Diagnostics → **Crash logs** | Collected, not shared, not optional, not linked to the account: the stack trace, device model, and OS and app version from an uncaught error in a release build |
| Diagnostics → **Performance data**, **Other diagnostic data** | Not collected |
| Data used for advertising or tracking | None |

"Not optional" is the honest answer: crash reporting is switched on in every
release build and there is no in-app switch (`docs/crashlytics.md`, D5).

## The privacy manifest

### State today

The app-level manifest landed in **#617**, at
`app/ios/Runner/PrivacyInfo.xcprivacy`, wired into the Runner target. That file is
the source of truth for what the bundle declares; this section says how it and the
App Privacy label have to line up before submission.

### What the manifest declares

Ten collected data types, all for app functionality and none tracking. Nine are
linked to the account; Crash Data is not: Name, Email Address, Phone Number,
Physical Address, Precise Location, Purchase History, Device ID, Other User
Content, User ID and Crash Data. That is the same ten this label declares.
Crash Data came with the Crashlytics PR (`docs/crashlytics.md`); it is the only
entry not linked to the account.

Its `NSPrivacyAccessedAPITypes` array is empty, on purpose, and the reasoning is
worth keeping (it is in the file's own comments): the app's own Swift and Dart
code calls no required-reason API; `NSUserDefaults` is reached only through
`shared_preferences_foundation`, which ships its own manifest declaring
`NSPrivacyAccessedAPICategoryUserDefaults` (`1C8F.1`), and `firebase_messaging`
ships one declaring `CA92.1`; `dart:io`'s file and boot-time calls live in
`Flutter.framework`, which declares its own.

### The two entries added, and the one taken out

The manifest landed in #617 with seven types. Two belonged in it and one did not
belong in either file. Each call was made from the sending code, not from what the
policy says in general terms:

| Change | Where the data leaves the app |
| --- | --- |
| **Other User Content added** | The note on an order line (`p_lines[].note`, resolved by `place_order_lines`, migration 0165) and the address line's `p_floor`, `p_apartment`, `p_landmark` and `p_note` (`supabase_orders_gateway.dart:66-79`, migration 0156). Both are typed by the customer and stored with the order. `cancel_order` also takes a `p_reason`, but the app sends none today: the tracking screen calls it with no argument, so a cancel reason is not counted here. |
| **User ID added** | Every call the app makes is made under the session's account id: `auth.uid()` is the first thing `place_order`, `add_address`, `save_profile`, `request_my_account_deletion` and the rest read, and the push token is registered against it (`supabase_device_token_registry.dart:18`). An account id that is stored and sent is a User ID. |
| **Customer Support removed from the label** | Nothing to point at. The support route is `supportActions` in `packages/help/lib/src/domain/support_contacts.dart`: it builds a `tel:` URI and a `https://wa.me` URI with the order number prefilled, and `url_launcher` opens them. The app composes text and sends none. The one "contact the team" action that does reach the backend, the rider's deletion request, stores a timestamp and no text (`request_my_account_deletion`, 0090), so it is not support data either. |

The policy keeps its support paragraph (section 2, "Support messages"). That is
correct and stays: the business does receive those messages, in WhatsApp. It is
the App Store label that describes what the app collects, and the app collects
none of it.

### The check that settles the rest

Before submitting, on a Mac, with the built IPA:

1. Unzip the IPA and list every `PrivacyInfo.xcprivacy` in `Payload/Runner.app` and
   in every framework under `Payload/Runner.app/Frameworks`.
2. Confirm the SDKs that must ship one do: Firebase, Google Sign-In, the
   geolocator, path_provider, url_launcher and sqflite plugins.
3. Confirm nothing in the app calls a required-reason API that no manifest in the
   bundle names. The four categories: UserDefaults, file timestamp, disk space,
   system boot time.
4. In Xcode: Product → Archive → Generate Privacy Report. That report is the
   answer sheet for this whole file. If it disagrees with the table above, the
   report wins.

### Keeping the three in step

The App Privacy label, the manifest and the in-app policy have to say the same
thing. They do now, because both lists come from the same place: name, email,
phone, address, precise location, orders, push token, the text the customer
types, and the account id; and crash diagnostics, which carry none of those and
are not linked. The policy is wider than the label on purpose in one place:
it describes the support messages the business answers in WhatsApp, which the app
never touches. Change the app, and change all three;
the policy's sections 2, 6 and 9 are the paragraphs that go stale first.
