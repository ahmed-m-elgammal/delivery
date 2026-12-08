# Marketak menu worker (`workers/menu-ai`)

Two capabilities for vendors, both server side, both stateless:

| Route | In | Out |
|---|---|---|
| `POST /translate` | one menu line, Arabic or English | the same line in the other language |
| `POST /extract` | one menu photo | a **draft** menu for a human to confirm |

Nothing this worker returns is published. `/extract` produces a draft that goes
into the existing import screen, which queues `item_edits` rows as **pending**;
only an admin approval (`approve_item_edit`, migration 0032) writes live items.
See "The queue" below.

The Flutter app never calls this worker and never holds a secret. The app calls
our backend, the backend calls the menu photos gateway, and the gateway calls
this worker through its `MENU_AI` **service binding**, which never leaves
Cloudflare.

The production worker therefore has **no public address**: `wrangler.toml` sets
`workers_dev = false`, and the deploy workflow asserts it after every deploy. The
**preview** worker (`marketak-menu-ai-preview`) is public, because a pull request
deploy has to be callable by the proof.

The `x-internal-secret` header is defence in depth, not the way in. When
`INTERNAL_SHARED_SECRET` is set on the worker it is enforced on every request;
when it is not set the worker is answering only through a binding, and there is
no secret for Ali to paste. `GET /health` reports `secret_gate: "on" | "off"`, so
a caller never has to guess.

Provider today: **Cloudflare Workers AI**, and extraction now runs on the same
24B multimodal model as translation (`mistral-small-3.1-24b-instruct`): the 11B
vision model could not read a dense real page, answering a two page menu with 272
and 409 rows and a 30 row page with two. Nothing changes for Ali: no new licence
to accept, because the account already accepted this model's terms.
The two capabilities call `src/ai.ts`, which is the only file that talks to a
model; the model ids and both prompts live in `src/config.ts`. Swapping the
provider later is those two files, and neither endpoint changes.

## Inputs

`/extract` is designed to take the image two ways, and says which one works:

| Way in | Today |
|---|---|
| the image bytes in the request (`content-type: image/jpeg` or `image/png`/`webp`) | **works** |
| a JSON body `{"object_key": "menus/xyz.jpg"}` naming a stored object | **not enabled**: answers `501 not_enabled` |

Menu photos are on Supabase Storage today and move to Cloudflare R2, because R2
has no egress fees. When that move happens, `extractMenu` in `src/ai.ts` reads
the object through an R2 binding and hands the same bytes to the model; the
draft, the limits and both endpoints stay as they are. `GET /health` reports
`object_input: "not_enabled"` so a caller never has to guess.

## Config

Everything that changes is in `src/config.ts`:

- `TRANSLATE_MODEL`, `EXTRACT_MODEL`, `EXTRACT_INPUT` - the two Workers AI model
  ids and the shape the photo is sent in (`chat` for a multimodal chat model,
  `image` for the llama-3.2-vision shape).
  Translation runs on `@cf/mistralai/mistral-small-3.1-24b-instruct` (zero data
  retention, $0.351/M input, $0.555/M output, no reasoning pass, so a 400 token
  budget goes on the translation). `@cf/google/gemma-4-26b-a4b-it` was cheaper
  but answered empty on one call in four with the same budget. Before that it was
  `@cf/meta/llama-3.1-8b-instruct` until Cloudflare deprecated that id on
  2026-05-30 and every call failed with error 5028; each swap was this one line,
  which is the point of the file.
- `LIMITS.extract_chunks` - how many passes one photo may take (see "A page
  that does not fit in one reply").
- `PROVIDER` - the name every response carries.
- `LIMITS` - characters per translation, image bytes, items and categories per
  photo, output tokens, the confidence floor.
- `translatePrompt`, `EXTRACT_PROMPT` and `continuationPrompt` - the prompts.

Limits that matter:

| Limit | Value | Where it is enforced |
|---|---|---|
| Image bytes | 2 MB (`LIMITS.image_bytes`) | `/extract` answers `413 image_too_large` **before the model is called** |
| Characters per translation | 600 | `/translate` answers `413` |
| Items per photo | 150 | `src/draft.ts` truncates and adds a warning |
| Passes per photo | 2 (`LIMITS.extract_chunks`) | `src/ai.ts` stops as soon as one pass finishes the page |

## Deploy

`.github/workflows/workers-deploy.yml`:

Every run deploys `marketak-menu-ai-preview`, makes it public, sets its secret
and proves both routes there, because the production worker has no address a
runner could call.

- **pull_request from a branch in this repo** does exactly that and stops. The
  preview name is a literal in the workflow, so a pull request can never resolve
  to the production name.
- **push to `main`** that touches `workers/` does the same, then deploys
  `marketak-menu-ai` with no workers.dev address and fails if one exists.
- **workflow_dispatch** behaves like a push to `main`.

The repo is public, so a pull request from a fork never runs this job: it is
guarded on `github.event.pull_request.head.repo.full_name == github.repository`,
and GitHub does not hand repo secrets to fork pull requests anyway. The preview
worker does get a real `INTERNAL_SHARED_SECRET`, because it exists to prove the
secret gate.

One-time, before the first extraction: the vision model's licence has to be
accepted for the account. The deploy job sends this call itself; by hand:

```bash
curl -sS -X POST \
  "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/ai/run/@cf/meta/llama-3.2-11b-vision-instruct" \
  -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
  -H 'content-type: application/json' \
  -d '{"prompt":"agree"}'
```

The shared secret is a Worker secret, never a file in this repo, and it is
**optional**: production has no public address, so the binding is the gate.

```bash
cd workers/menu-ai
printf '%s' "$INTERNAL_SHARED_SECRET" | npx wrangler secret put INTERNAL_SHARED_SECRET --name marketak-menu-ai
```

The preview worker always gets one, from the optional repo secret
`WORKER_INTERNAL_SECRET` when it is set and a per-run value otherwise. If it is
not set, the quality gate step is skipped with that reason in the step summary:
those numbers would describe a secret the backend cannot use. The proof itself
still runs and still prints its numbers, and it cannot fail a build on how well
the model read the page (see "Proof").

Local run: `npm install && npx wrangler dev --var INTERNAL_SHARED_SECRET=dev-secret`.

## The two curls

Production has no public address, so these are run against the preview worker,
or from inside Cloudflare through the gateway's binding.

```bash
WORKER=https://marketak-menu-ai-preview.<subdomain>.workers.dev
SECRET=...   # the preview worker's INTERNAL_SHARED_SECRET

# 1. translate one menu line (Arabic in, English out; swap the text for English)
curl -sS -X POST "$WORKER/translate" \
  -H "x-internal-secret: $SECRET" \
  -H 'content-type: application/json' \
  -d '{"text":"شاورما فراخ"}'

# 2. extract a draft from a menu photo (the body is the image bytes)
curl -sS -X POST "$WORKER/extract" \
  -H "x-internal-secret: $SECRET" \
  -H 'content-type: image/jpeg' \
  --data-binary @menu.jpg
```

Both answer JSON. A request without `x-internal-secret`, or with the wrong one,
is `401`; there is no public route.

### `/translate`

Request: `{"text": "شاورما فراخ"}`, optionally `"to": "ar" | "en"` (default: the
other language of the detected one). Limit: 600 characters per call, one menu
line per call.

```json
{ "from": "ar", "to": "en", "source": "شاورما فراخ", "translation": "Chicken shawarma",
  "provider": "workers-ai", "model": "@cf/google/gemma-4-26b-a4b-it" }
```

### `/extract`

Request body: the image bytes, `content-type` `image/jpeg`, `image/png` or
`image/webp`, up to 2 MB. The dashboards resize to about 150 KB before upload,
so send the resized file.

```json
{
  "status": "draft",
  "needs_manual_entry": false,
  "message": "Check every row before queueing: an admin approves the menu before it goes live.",
  "published": false,
  "provider": "workers-ai",
  "model": "@cf/mistralai/mistral-small-3.1-24b-instruct",
  "attempts": 1,
  "chunks": [
    { "chunk": 1, "items": 30, "partial": false, "read": [{ "name_ar": "بانية", "price_text": "70" }] }
  ],
  "currency": "EGP",
  "source": { "mime_type": "image/png", "bytes": 108454 },
  "categories": [{ "ar": "كريبات الفراخ" }],
  "items": [
    {
      "category": { "ar": "كريبات الفراخ" },
      "name": { "ar": "بانية" },
      "description": {},
      "is_available": true,
      "photo_ref": null,
      "variants": [{ "label": null, "price": 7000, "price_text": "70", "needs_review": false }],
      "confidence": { "name": 0.95, "description": 1, "category": 0.95, "price": 0.9 },
      "review": { "name": false, "description": false, "category": false, "price": false },
      "needs_translation": ["en"],
      "needs_review": false
    }
  ],
  "unreadable": [],
  "counts": { "categories": 1, "items": 1, "flagged": 0, "needs_translation": 1, "unreadable": 0 },
  "warnings": []
}
```

`status` is what the import screen switches on, and the worker decides it from
what came back, never from how confident the model sounded:

| `status` | When | What the vendor sees |
| --- | --- | --- |
| `draft` | rows came back, no pass was cut | the rows, each flagged or not |
| `partial` | a pass was cut or failed, so part of the page is missing | the rows it did get, plus `message` telling them to add the missing items by hand (`needs_manual_entry: true`) |
| `failed` | no rows at all | no menu, just `message`: add the items manually or upload a sharper photo |

A page that reads badly never arrives looking like a short menu. When the model
cannot answer at all, the status code says whose problem it is and `message` says
what to do next: `503` with `"error": "quota"` is the account's daily Workers AI
allocation being spent, and it reads as "add the items manually, or try again
later", not as a broken photo. `test/status.test.ts` holds that contract and runs
without a model, a network or an account.

Rules the code enforces, whatever the model says:

- **Prices are integers of piasters.** The model copies the printed price into
  `price_text`; `src/prices.ts` converts it ("70" to 7000, "45.5" to 4550). No
  arithmetic ever happens inside a model.
- **Money is shown in Western digits in both languages.** Arabic-Indic digits are
  accepted on the way in and normalised, so a printed ٧٠ comes back as
  `price_text: "70"` and `price: 7000`: the display layer never has to know.
- **No price that is not printed.** A price the parser cannot read is `null`
  and the variant is flagged. A missing price is never filled with a neighbour's
  price or a guess.
- **Doubt and translation are kept apart.** `confidence` is the model's own 0 to
  1 estimate per field and `review` is the decision (below 0.7, or a price that
  did not parse): that is doubt about a printed value. `needs_translation` lists
  the languages the menu does not print, which is work for the vendor, not a
  misreading. `needs_review` is true when any field is in doubt.
- **A line nobody can read is reported, not invented.** It goes in `unreadable`
  with a reason.
- **A printed dash is a value, not a gap.** The model copies the dash into
  `price_text`, and the row comes back with `price: null` and
  `needs_review: true`: the vendor sees the row and supplies the price, and no
  neighbouring price is copied onto it.
- **Two cheap checks flag the classic dense-page slips**, with no second model
  call: a smaller size priced above a larger one, and a base row priced above its
  own "large" or "double" sibling (the two drinks on the proof menu came back
  swapped once, which is what this catches). The rows are flagged with a
  `review_reason`, never corrected: the worker does not edit a printed price.
- **A heading is not an item.** A row with no price whose name is one of the
  model's own section headings is dropped before the draft.

### A page that does not fit in one reply

Thirty rows of Arabic with a price each do not fit in one vision reply: the model
stops at about 99 seconds with the JSON still open, and before this was handled
the whole call came back `502 truncated` with nothing extracted at all.

Two things fixed it. The model now answers in short rows (`config.ts`,
`EXTRACT_PROMPT`): `["##","المشروبات",""]` starts a section and
`["","كانز بيبسي","","15"]` is one item, with a `"?"` for a row the model is
unsure of. A verbose item object cost about 250 tokens, so thirty rows ran past
the output cap; a row costs about ten, and `src/draft.ts` expands rows into the
same draft shape as before. Second, the worker reads the same photo again when
the first pass stopped early, and tells that pass where to carry on from: the
last item the first pass actually wrote (`continuationPrompt`).

Splitting the page into
bands and asking for one band per pass was tried first and lost rows on both
sides of the seam: 11 items in the top band and 1 in the bottom band of a 30 row
menu, because a small vision model cannot see where a band ends.

- A pass that finishes the page ends the work: a menu that fits costs one call.
- A pass that is cut still gives up the items it finished, including in the
  short-row schema: a finished row is a complete `[...]`, so the rows before the
  cut are kept even though the reply has no closing brace. A draft built from a
  cut page comes back with `partial: true` and a warning naming the part that is
  missing, never as a silent short menu.
- `chunks` in the response says what each pass produced, so a page that keeps
  failing is diagnosed from the response instead of from a log hunt.
- The vendor still photographs one whole menu. Nothing about the split reaches
  the app or the vendor.

## The queue: how a draft becomes live items

`items[]` is deliberately the same shape the web import already builds in
`web/src/features/menu-import/domain/proposals.ts`:

| Draft field | Import queue (`ProposedItem`) |
|---|---|
| `name`, `category`, `description` | `{ar, en}` localized text, same as `items.name` |
| `variants[].label` | variant label (`null` = the default variant of a plain item) |
| `variants[].price` | `item_variants.price`, integer piasters |
| `is_available`, `photo_ref` | same fields |
| `review`, `confidence`, `needs_review`, `needs_translation` | not stored: the import screen shows them so a human fixes the flagged rows before confirming |

So the path is unchanged, on purpose:

1. the vendor takes a photo in the dashboard;
2. the backend calls `/extract` and shows the draft on the import screen, with
   the flagged rows marked;
3. the vendor fixes the flagged fields and presses confirm;
4. `planSubmission` writes one `item_edits` row per item with `status = 'pending'`
   (migration 0031) - nothing is live;
5. an admin approves (`approve_item_edit`, migration 0032) and only then do the
   category, item and variants become live rows.

A draft with a `null` price cannot be queued as it is: `approve_item_edit`
requires a whole piaster price, which is exactly why the flagged row waits for
a human instead of guessing.

## Proof

`test/prove.mjs` runs both routes against a deployed worker and checks the gate,
the translations and the draft, including that no returned price is one the menu
never printed, and how many prices land on the row they are printed on.

Only a broken worker fails the build (no answer, no draft, a price the menu never
printed). How well the model read this page is printed as numbers, per pass, and
needs `--strict` to fail anything:

```bash
node test/prove.mjs --url "$WORKER" --secret "$SECRET" --image test/fixtures/menu-ar.png
```

`test/photo-report.mjs` does the same for a **real phone photo**, which has no
ground truth to compare against, so it prints every row with its printed price
text, its piasters and its flags, and never fails a build:

```bash
node test/photo-report.mjs --url "$WORKER" --secret "$SECRET" \
  --image test/fixtures/real/opa-page1.jpg --image test/fixtures/real/opa-page2.jpg
```

`test/fixtures/real/` holds two phone photos of one printed Arabic menu (OPA!,
both pages), which the deploy workflow runs on every deploy.

`test/fixtures/menu-ar.png` is **rendered** from
`web/tests/fixtures/menus/plainmenu.csv` by `test/make-fixture.py` (real menu
text and prices, typed from Ali's photos; layout drawn with the repo's Cairo
font). It is a rendered page, not a phone photo: a photo of a real printed menu,
with glare, folds and a cracked screen, is still the test that counts.

## Free tier

Workers AI: 10,000 neurons a day for the whole Cloudflare account, reset at
00:00 UTC, and requests fail once they are used
(https://developers.cloudflare.com/workers-ai/platform/pricing/). A 30 item menu
is one `/extract` call and usually one model call (a second pass only when the
first stops early); a whole menu translated line by line is about 30 `/translate`
calls.

That 10,000 is the platform's allowance for the account, not one vendor's. The
gateway in `workers/menu-photos` budgets `DAILY_NEURON_BUDGET`, 4,000 neurons a
UTC day per signed-in account, and reserves 360 before each photo, refining the
reservation to what the call actually cost once it answers. One vendor's photos
therefore stop well before the account's allowance is gone, and a spent budget
answers 429 `quota` rather than a broken photo.
