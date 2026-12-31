# Plan v1: ready-made templates in the announcement section

Written 31 December 2026 against `main` at commit `a3b8de07` (298 files in `supabase/migrations`, highest number 0381). Nothing below is built. The commit that carries this file adds this file and nothing else.

You asked for three or four templates for a new offer and a couple for a new shop, in the announcement section that already exists, so you pick one, fill in the few things that change, and push. No automation, no scheduling, no setup per use.

---

## 1. The short answer

1. **The announcement section is a blank form of five fields today**: title and message in Arabic, title and message in English, and a picture link. Nothing is saved as a draft and nothing can be reused. Every send starts from an empty page (`web/src/features/admin-notifications/presentation/components/NotificationsView.tsx:85-96`).
2. **A template is a starting draft, not a new way to send.** The sending path stays exactly as it is: both languages filled, a minute of waiting, a call-back while it waits, and the number of phones typed when the reach is large. The smallest honest change is a small change to the dashboard screen, not a new table to pick from and not a new sending path.
3. **A designed card like the FAST one is possible on the push today.** The announcement row has a picture field and the push carries it: a big picture on Android, an attachment on iPhone. What is missing is a way to put a picture in without hosting it somewhere else first, because the field takes a pasted link and nothing in the dashboard stores announcement pictures.
4. **A template that says "10% off" must carry a real code.** Discounts in Marketak are codes the customer types in the cart, and the cart prices them on the server. A push promising a discount that no live code backs is a lie the customer finds out at checkout. So the offer templates take a code picked from your live codes, and the wording is built from that code's own percentage and end date.
5. **What I would build first: the text templates, then the card.** The words are the offer; the card is what makes it look like FAST. The text templates are one small change in the dashboard with no migration, no server change and no app release, and you can use them the day they merge. The card is two more steps and I would do them next, not instead.

---

## 2. What the announcement section is today

The screen is `/admin/notifications` (`web/src/app/admin/notifications/page.tsx`), drawn by `NotificationsView` with its logic in `useAnnouncements`. Two tabs: writing one, and what was already sent.

The five fields, and what the server does with them, are one table and one function (`supabase/migrations/0340_an_announcement_waits_its_minute.sql`):

```sql
create table if not exists announcements (
  id uuid primary key default gen_random_uuid(),
  title_ar text not null check (char_length(title_ar) between 1 and 120),
  title_en text not null check (char_length(title_en) between 1 and 120),
  body_ar text not null check (char_length(body_ar) between 1 and 500),
  body_en text not null check (char_length(body_en) between 1 and 500),
  image_url text check (image_url is null or char_length(image_url) <= 500),
  target_count int not null,
  scheduled_for timestamptz not null,
  dispatch_id uuid references push_dispatches (id) on delete set null,
  created_by uuid not null references users (id),
  created_at timestamptz not null default now(),
  canceled_at timestamptz,
  canceled_by uuid references users (id)
);
```

So an announcement carries: two titles, two messages, a picture link, the count of phones it went to, the moment it is due, who wrote it, and whether it was called back. There is no target, no audience, no city, no shop, and no link into the app. It goes to every phone that has the app.

What happens on send, in order:

1. `send_announcement` refuses an empty language, a picture link that is not `https://`, and anything longer than the limits above.
2. It counts the phones itself (`device_tokens`) and refuses with "no phone registered" when there are none, recording the attempt.
3. At or above `announcement_confirm_threshold` (a setting, 200 by default) it writes nothing and asks you to type the number of phones first.
4. It writes the announcement and a dispatch row, and waits at least `announcement_min_delay_sec` (a setting, 60 seconds) so you can still call it back (`:171`). `cancel_announcement` works until that moment and then answers "it had already gone".
5. A sweep runs every minute on pg_cron and hands each due row to the `send-push` function (`:237`, `:288-289`).
6. `send-push` reads every phone's token and its language, and sends each phone the language it reads: the Arabic text to Arabic phones, the English text to English phones (`supabase/functions/send-push/store.ts`, `announcementTargets`). One message per phone, not a topic, not a broadcast list.
7. The Sent tab shows each one with its state, how many phones took it, and how many tokens were dropped as dead.

Two rules this sits under, worth knowing before we add anything: a push exists only because an order changed state, and an announcement is the one exception you granted on 25 December (`AGENTS.md` rule 2, `supabase/migrations/0340...sql:1-12`). The repo also says plainly that FAST's notification screen, a marketing feed with no timestamps, is a thing not to copy (`docs/open-items.md:261`). Templates do not widen that exception: they are still one announcement, written by you, sent by hand, in the same channel as the order pushes and muted with them.

---

## 3. Can the push carry a designed card like the one you sent?

Yes. The picture path is already built and tested end to end:

- The picture goes on the push as `notification.image` on Android (a big picture in the shade) and as `aps.mutable-content` plus `fcm_options.image` on iPhone (`supabase/functions/send-push/payload.ts:175-211`, the image lines at `:186`, `:192`, `:210`).
- On iPhone the app's notification service extension downloads the picture and attaches it before the push is shown, with a bounded download so a slow connection loses the picture and not the push (`app/ios/NotificationService/NotificationService.swift:29-50`).
- On Android there is no custom service in the app, only the notification channel, so the system draws the push and its big picture (`app/android/app/src/main/kotlin/com/jaylak/mobile/OrderUpdatesChannel.kt`).

What is missing is the middle: **where the picture lives.** The field is a pasted link with the hint "a public https link to the picture the push shows" (`web/src/i18n/en-notifications.ts:15-16`). Nothing in the dashboard uploads an announcement picture. The only picture storage in the product is the `menu-photos` worker in front of the R2 bucket, and every write route on it belongs to a signed-in vendor: menu photos, item photos, and a logo or cover (`workers/menu-photos/README.md:9-15`). Reads of a stored logo or menu photo are open to anybody, with no token (`workers/menu-photos/src/photos.ts:93`, and `access-control-allow-origin: *` at `:132` and `:145`).

So today, to send the FAST card, you make the card somewhere else, host it somewhere public, and paste the link. That is the "hard work on setup" you do not want, and it is the one piece of your request the dashboard cannot do yet.

One more limit to know: a picture shows in the notification shade. Inside the app, an announcement that arrives while the app is open shows as a text line, with no picture (`packages/notifications/lib/src/presentation/push_host.dart:51`). That is the app's own behaviour and it does not change with templates.

---

## 4. What an offer template is allowed to promise

Discounts in Marketak are codes. `promos` holds a code, whether it applies to products or the delivery fee or both, whether it is a percentage, a fixed amount or free delivery, its dates, and whether it is single use or reusable (`supabase/migrations/0009_promos.sql:2-22`). A shop's own code only goes live after Marketak approves it (`supabase/migrations/0141_vendor_promos.sql:14-20`), and the cart prices the code on the server, never in the app.

That gives the templates a rule I would hold to: **an offer template that names a percentage names a code, and the percentage and the end date come from that code, not from typing.** Then the push, the code and the cart agree by construction. The picker can list your live codes, because the admin console already reads them (`web/src/features/admin-promos/domain/promos.ts`).

The two offer templates that carry no discount, "new on the menu" and "still open until", promise nothing the app has to honour, so they need no code.

There is a second surface worth knowing about: the home popup inside the app is a different table, `offer_popups`, with a shorter limit (title 80, body 300) and a promo code column, written from `/admin/offers` (`supabase/migrations/0048_offer_popups.sql:1-10`). It is text only, with no picture, and that is on purpose. If you want the same offer to appear inside the app as well as in the push, that is a second button later; it is not part of this plan.

---

## 5. The templates I propose

Four for an offer, two for a new shop. Each one is a starting draft: it fills the four text fields with the words below, and leaves the blanks for you to fill. The shop's two names, its type and its area can fill themselves from the shops list, so you are not typing them.

The six, with the name each one would carry on its button:

| # | Button, Arabic | Button, English | What it is |
| --- | --- | --- | --- |
| O1 | خصم % على منيو محل | Percent off a menu | A percentage off one shop, with a code |
| O2 | توصيل ببلاش | Free delivery | Free delivery from one shop over a minimum, with a code |
| O3 | جديد على المنيو | New on the menu | A new item at one shop, no discount |
| O4 | فاتح لحد | Open until | One shop still open at a late hour, no discount |
| S1 | محل جديد | A new shop | A shop that just joined |
| S2 | محل جديد بكود | A new shop with a code | A shop that just joined, with a welcome code |

### Offers

**O1. A percentage off one shop's menu** (the shape of the card you sent)

| Filled by you | From the code or the shop, by itself |
| --- | --- |
| shop, and the code | the percentage, the last day, both names of the shop |

- Arabic title: `خصم {percent}% على منيو {shop}`
- Arabic message: `اطلب من {shop} بكود {code} وخد خصم {percent}% لحد {day}.`
- English title: `{percent}% off {shop}'s menu`
- English message: `Order from {shop} with code {code} and take {percent}% off, until {day}.`

**O2. Free delivery from one shop**

| Filled by you | By itself |
| --- | --- |
| shop, the minimum order, and the code | the last day, both names of the shop |

- Arabic title: `توصيل ببلاش من {shop}`
- Arabic message: `اطلب من {shop} بـ {min} جنيه أو أكتر، والتوصيل علينا بكود {code} لحد {day}.`
- English title: `Free delivery from {shop}`
- English message: `Spend {min} EGP or more at {shop} and delivery is on us, with code {code}, until {day}.`

**O3. Something new on a shop's menu** (no discount, nothing to honour)

| Filled by you | By itself |
| --- | --- |
| shop, and the item or two | both names of the shop |

- Arabic title: `جديد على منيو {shop}`
- Arabic message: `{item} بقى متاح على {shop}. اطلبه النهاردة.`
- English title: `New on {shop}'s menu`
- English message: `{item} is on {shop}'s menu now. Order it today.`

**O4. Still open until a time** (no discount)

| Filled by you | By itself |
| --- | --- |
| shop, and the time | both names of the shop |

- Arabic title: `{shop} فاتح لحد {time}`
- Arabic message: `لو لسه صاحي، اطلب من {shop} قبل {time}.`
- English title: `{shop} is open until {time}`
- English message: `Still awake? Order from {shop} before {time}.`

### A new shop

**S1. A shop just joined**

| Filled by you | By itself |
| --- | --- |
| shop, and the area | both names of the shop, its type, the area if its branch has one |

- Arabic title: `جديد على ماركتك: {shop}`
- Arabic message: `{shop} بقى متاح في {area}. اطلب منه النهاردة.`
- English title: `New on Marketak: {shop}`
- English message: `{shop} is now open in {area}. Order from it today.`

**S2. A shop just joined, with a welcome code**

| Filled by you | By itself |
| --- | --- |
| shop, and the code | the percentage, the last day, both names of the shop |

- Arabic title: `{shop} وصل، وخد {percent}% على أول أوردر`
- Arabic message: `استخدم كود {code} على أول أوردر من {shop} لحد {day}.`
- English title: `{shop} is here, with {percent}% off your first order`
- English message: `Use code {code} on your first order from {shop}, until {day}.`

All six fit the limits the server enforces (120 for a title, 500 for a message) with room to spare, even with a long shop name and an Arabic date.

---

## 6. Card or text, and what I would build first

**Both, text first.**

The words are the offer. A card with no code and no end date is a picture of an offer, and the notification shade still shows a title and a message under it, so the card does not remove the need for the words. And the text templates are the only part that can ship this week with nothing new to set up: no migration, no new route, no app release, no new service.

The card is what makes the push look like FAST, and it is worth doing next. Two reasons to build it in the dashboard rather than on a server: the Arabic is drawn by the browser's own text engine, so the letters join correctly without us owning a text renderer, and the shop's logo and its dish photos can already be read from another origin, so they can be drawn straight onto the card (`access-control-allow-origin: *` on those reads, `workers/menu-photos/src/photos.ts:132`, `:145`).

What I would not build: a separate design tool, or a picture editor. Two fixed card designs that take a logo, one dish photo and one line of text are enough for what you described, and they keep the send screen a send screen.

---

## 7. The plan, phase by phase

### Phase 1: the six templates (one small change, nothing to set up)

**What you do.** Open Announcements. Above the five fields there is a row of template names, the six in the table above. Tap the first one, "خصم % على منيو محل". The four text fields fill with the words above, and the blanks are left for you: pick the shop from the list, pick the code from your live codes. The percentage and the last day fill themselves from the code. Change anything you like, then send exactly as today: it waits its minute, you can call it back, and above 200 phones it asks you to type the number.

**What changes underneath.** One new file, `web/src/features/admin-notifications/domain/presets.ts`, holding the six templates in both languages and the names of their blanks. `NotificationsView.tsx` gains the picker, which fills the draft it already holds. New keys in `web/src/i18n/en-notifications.ts` and `ar-notifications.ts`, both languages in the same commit (rule 2). The shop and code pickers reuse what the console already reads: the vendors list and the promos list.

No migration, no new function, no change to `send-push`, no app release. Every file stays under the 350-line cap (rule 4).

**The trade-off to know.** The template words live in the dashboard's own files, so changing the wording later is a small deploy, not something you do from the console. If you want to edit the wording yourself, that is a table plus a small screen (phase 5).

### Phase 2: put a picture in without hosting it

**What you do.** Next to the picture field there is an upload button. Pick a PNG or JPEG, the console shrinks it, stores it, and the field fills with a public link. Nothing to host, nothing to paste.

**What changes underneath.** A new route on the picture worker the product already uses: `POST /announcement` for a signed-in admin, storing at `announcements/<uuid>.<ext>`, and an open read at `GET /announcement/<file>`. The list of keys that may be read in public gains that prefix (`workers/menu-photos/src/config.ts:87-94`), and the daily allowance follows the shape that logo uploads already use (`supabase/migrations/0190_branding_upload_allowance.sql`). On the dashboard side, a small gateway modelled on `web/src/features/branding/data/branding-gateway.ts`, with the shrink step from `shrink-picture.ts`. The push needs no change at all.

**The risk to accept.** A picture link that is slow or broken shows the push without the picture. That is already the behaviour and it is the right one: a push is worth more than its photo.

### Phase 3: the card itself

**What you do.** Pick a card design, offer or new shop. The console draws it with the shop's logo and one of its dish photos, shows it to you as it will look, and puts it on the push when you send.

**What changes underneath.** A card component in the dashboard that draws two fixed designs on a canvas, fills the text and the pictures, exports a PNG, and uploads it through phase 2. No new service and no new server code. This is the biggest piece of the whole plan, and it is the one worth showing you before it is built.

### Phase 4: the tap (app work, not dashboard work)

Today a tap on an announcement opens nothing specific: the app reads the two sentences and nothing else (`packages/notifications/lib/src/domain/push_message.dart:116-124`), and a tap goes to the order opener (`push_host.dart:42`). A new-shop push that opens that shop when tapped needs a field on the announcement and a new app build. Worth deciding separately, because it is the only part that cannot ship without a store update.

### Phase 5: only if you want it

A screen to edit the template wording yourself. A table, a read function and a small screen. Nothing you asked for needs it.

---

## 8. What I did not check, and the five things I need from you

I did not open either Supabase project, so I do not know today's reach or what the last announcements did. The reach number on the screen is the server's own count, and the confirmation threshold is a setting, 200 by default.

I did not read the FAST screenshot itself, because it is in your message and not in the repo. The card in phase 3 is described from your description of it: a designed card, an Arabic headline, the shop's logo, food photography.

I searched for anything already saved or reusable before proposing this: no file in the repo is named for a template or a preset except the menu import's own column template, no migration mentions either word, and the announcement table has no draft, preset or reuse column. The Sent tab lists what went and offers no way to send one again (`SentList.tsx`).

1. **Text first, then the card?** My recommendation, and the reason is in section 6.
2. **Do the discount templates take a live code, so the percentage and the last day come from the code?** My recommendation. The alternative is a template that says a percentage you type, and then nothing in the app backs it.
3. **Which of the six do you want?** Say yes or no to each; nothing is built until you do.
4. **Does a new-shop push need to open that shop when tapped?** That is phase 4 and it needs an app release.
5. **The template wording: fixed in the dashboard, or editable by you from a screen?** Fixed is phase 1. Editable is phase 5, and it costs a migration and a screen.
