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

The Flutter app never calls this worker and never holds its secret. The app
calls our backend, the backend calls the worker with the shared secret header.

## Config

Everything that changes is in `src/config.ts`: the two model ids, both prompts,
and the limits (image size, characters per translation, items per photo,
confidence floor). Swapping a model is one line there.

## Deploy

The GitHub Action `.github/workflows/workers-deploy.yml` deploys on every push
to `main` that touches `workers/`, and by hand from the Actions tab
(`workflow_dispatch`). It uses the repo secrets `CLOUDFLARE_API_TOKEN` and
`CLOUDFLARE_ACCOUNT_ID`.

One-time, before the first extraction: the vision model's licence has to be
accepted for the account. The deploy job sends this call itself; to do it by
hand:

```bash
curl -sS -X POST \
  "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/ai/run/@cf/meta/llama-3.2-11b-vision-instruct" \
  -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
  -H 'content-type: application/json' \
  -d '{"prompt":"agree"}'
```

The internal shared secret is a Worker secret, never a file in this repo:

```bash
cd workers/menu-ai
printf '%s' "$INTERNAL_SHARED_SECRET" | npx wrangler secret put INTERNAL_SHARED_SECRET
```

The deploy job sets it from the optional repo secret `WORKER_INTERNAL_SECRET`.
If that secret is not set, the job generates a fresh one for that run only and
warns in the log: the deploy then works but the backend cannot know the secret.
Ali has to add `WORKER_INTERNAL_SECRET` to the repo secrets and the same value
to the backend before this goes near production.

Local run: `npm install && npx wrangler dev --var INTERNAL_SHARED_SECRET=dev-secret`.

## The two curls

```bash
WORKER=https://marketak-menu-ai.<subdomain>.workers.dev
SECRET=...   # the INTERNAL_SHARED_SECRET value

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
{ "from": "ar", "to": "en", "source": "شاورما فراخ", "translation": "Chicken shawarma", "model": "@cf/meta/llama-3.1-8b-instruct" }
```

### `/extract`

Request body: the image bytes, `content-type` `image/jpeg`, `image/png` or
`image/webp`, up to 2 MB. The dashboards resize to about 150 KB before upload,
so send the resized file.

```json
{
  "status": "draft",
  "published": false,
  "model": "@cf/meta/llama-3.2-11b-vision-instruct",
  "currency": "EGP",
  "categories": [{ "ar": "كريبات الفراخ" }],
  "items": [
    {
      "category": { "ar": "كريبات الفراخ" },
      "name": { "ar": "بانية" },
      "description": {},
      "is_available": true,
      "photo_ref": null,
      "variants": [{ "label": null, "price": 7000, "price_text": "70", "needs_review": false }],
      "confidence": { "name": 0.97, "description": 1, "category": 0.9, "price": 0.95 },
      "review": { "name": false, "description": false, "category": false, "price": false },
      "needs_review": false
    }
  ],
  "unreadable": [{ "text": "سجق", "reason": "no price printed" }],
  "counts": { "categories": 1, "items": 1, "flagged": 0, "unreadable": 1 },
  "warnings": []
}
```

Rules the code enforces, whatever the model says:

- **Prices are integers of piasters.** The model copies the printed price into
  `price_text`; `src/prices.ts` converts it ("70" to 7000, "45.5" to 4550). No
  arithmetic ever happens inside a model.
- **No price that is not printed.** A price the parser cannot read is `null`
  and the variant is flagged. A missing price is never filled with a neighbour's
  price or a guess.
- **Every field carries its confidence and its flag.** `confidence` is the
  model's own 0 to 1 estimate; `review` is the decision (`confidence` below
  0.7, or missing text, or an unparsed price). `needs_review` is true when any
  field is flagged.
- **A line nobody can read is reported, not invented.** It goes in
  `unreadable` with a reason.

## The queue: how a draft becomes live items

`items[]` is deliberately the same shape the web import already builds in
`web/src/features/menu-import/domain/proposals.ts`:

| Draft field | Import queue (`ProposedItem`) |
|---|---|
| `name`, `category`, `description` | `{ar, en}` localized text, same as `items.name` |
| `variants[].label` | variant label (`null` = the default variant of a plain item) |
| `variants[].price` | `item_variants.price`, integer piasters |
| `is_available`, `photo_ref` | same fields |
| `review`, `confidence`, `needs_review` | not stored: the import screen shows them so a human fixes the flagged rows before confirming |

So the path is unchanged and unchanged on purpose:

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

`test/prove.mjs` runs both endpoints against a deployed worker and checks the
gate, the translations and the draft, including that no returned price is
missing from the printed menu:

```bash
node test/prove.mjs --url "$WORKER" --secret "$SECRET" --image test/fixtures/menu-ar.png
```

`test/fixtures/menu-ar.png` is **rendered** from
`web/tests/fixtures/menus/plainmenu.csv` by `test/make-fixture.py` (real menu
text and prices, typed from Ali's photos; layout drawn with the repo's Cairo
font). It is a rendered page, not a phone photo: a photo of a real printed menu,
with glare, folds and a cracked screen, is still the test that counts.

## Free tier

Workers AI bills in neurons and Workers allows 100,000 requests a day on the
free plan (hosting doc, section 5). A 30 item menu is one `/extract` call; a
whole menu translated line by line is about 30 `/translate` calls.
