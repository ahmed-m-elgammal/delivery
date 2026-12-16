# What Ali has to supply

Everything below is a value this folder cannot invent, gathered in one place so it
can be collected in a single conversation. Each line says what it is, where it
lands, and why it cannot be guessed.

## Accounts and access

| # | Value | Used in | Why it cannot be guessed |
| --- | --- | --- | --- |
| 1 | Apple Developer Program team ID, and the App Store Connect app record | build signing, `DEVELOPMENT_TEAM`, `ExportOptions.plist` (audit P1) | Only Ali can enrol and own the account |
| 2 | The Apple ID that owns the app record | App Store Connect | ditto |

## URLs

| # | Value | Used in | Notes |
| --- | --- | --- | --- |
| 3 | Privacy policy URL (English) | `app-information.md`, required | The text is ready: `packages/legal/assets/legal/privacy.en.md`. Host it unchanged. |
| 4 | Privacy policy URL (Arabic) | the same page or its Arabic version | `privacy.ar.md`, same date |
| 5 | Terms of service URL | support page, and the app's own Legal footer points at the bundled copy | `terms.en.md` / `terms.ar.md` |
| 6 | Support URL | `listing-en.md`, `listing-ar.md`, **required** | Must show an email address, a phone number and a legal address. A contact form alone does not satisfy App Store Connect's wording. |
| 7 | Marketing URL | `listing-en.md`, optional | Leave empty if there is no site. A dead link is a rejection. |
| 8 | Rider demo video URL, **or** a decision to approve reviewers' accounts instead | `review-notes.md` | See the rider route section there. The video route needs nothing from Ali during review. |

## Contact details

| # | Value | Used in |
| --- | --- | --- |
| 9 | Review contact name, email and phone (international format, with the + and country code) | App Review Information, and the last line of the notes |
| 10 | Support phone number, in the format a customer would dial | support page; the app reads its support numbers from the `help_whatsapp_number` / support settings, so the page and the app must agree. **The description's last line promises support from every order, and the order screens draw no Call or WhatsApp control at all until that setting holds a number** (`SupportContacts.none()`, `main.dart`). Either set the number or cut that line. |
| 11 | Confirmation that **privacy@marketak.com** exists and is monitored | the bundled policy names it in section 16; a policy that points at a dead mailbox is a 5.1.1 problem |

## Legal entity

| # | Value | Used in |
| --- | --- | --- |
| 12 | Seller name as it should appear on the App Store | App Store Connect seller field (audit L17: it is not in the repo) |
| 13 | Legal address | support page, required by App Store Connect's support URL rule |
| 14 | Copyright line: year and entity, e.g. `2026 <entity>` | `app-information.md` |

## Decisions only Ali can make

| # | Decision | Default in this folder | What changes if he decides otherwise |
| --- | --- | --- | --- |
| 15 | Age rating: override to **18+** because the terms require 18 | overridden to 18+ | If he would rather have the 4+ the questionnaire computes, the terms' minimum age has to come down to 13. That is a legal change, not a listing one. |
| 16 | Alcohol, tobacco and vaping items in the launch catalog: **none**, or present | answered "None" | If a supermarket lists cigarettes, the age rating answer becomes Infrequent and the notes' claims about catalog content need a line. |
| 17 | Availability: **Egypt only** for 1.0 | Egypt only | Widening to the EU brings the DSA trader declaration; to Korea, a GRAC rating; to China, an ICP filing. |
| 18 | Version number to ship (the app says `0.0.1`) | `1.0.0` | The build that is uploaded has to carry whatever is chosen |
| 19 | The App Store name in both languages | `Marketak: Grocery Delivery` / `ماركتك: توصيل البقالة` | The name is editable until first submission and locked-ish after |
| 20 | How a review order is handled | the notes tell the reviewer they may place one and cancel it from the order screen | If Ali would rather nobody places a live order, the notes drop that paragraph and the reviewer stops at the Place order button. Someone then has to accept that the ordering flow is reviewed from screenshots only. |
| 21 | Written permission from each launch shop for its name, menu and photos | assumed held | The Content Rights declaration rests on it |

## Confirmations, not new values

| # | Check | Why it matters |
| --- | --- | --- |
| 22 | The `service_area_city` and `service_area_governorate` settings hold `Arish` / `العريش` and `North Sinai` / `شمال سيناء` in the production project | The listing says El Arish, the checkout line shows both names, and the notes give the reviewer a sample address there. The map names no city of its own. The defaults in `0054_service_area.sql` are already these. |
| 23 | At least one shop is live, open, and has a full menu during the review window | A reviewer who finds every shop closed cannot place an order, and `place_order` refuses with `vendor_closed` |
| 24 | The map tiles load from outside Egypt | Since 0175 (15 Dec 2026) the address step completes without a pin: a typed address saves and the seeded flat fee is unchanged. Check it anyway, so the reviewer sees the pin and not the fallback |
| 25 | `docs/ota-updates.md` and the Shorebird patch workflows are narrowed to fixes | The notes' update paragraph may only be pasted after that |

## One thing to fix before submitting, in code

Not a placeholder, but it belongs in the same round:

- `app/pubspec.yaml` is at `version: 0.0.1`. `CFBundleShortVersionString` comes
  from `FLUTTER_BUILD_NAME`, so the version in App Store Connect and the version
  in the binary are the same number, and today that number is not a 1.0.
- ~~`ITSAppUsesNonExemptEncryption` is missing from `Info.plist`.~~ Done in #615:
  it is `false` there now.
