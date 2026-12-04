# Marketak menu worker (`workers/menu-ai`)

Two capabilities for vendors, both server side, both stateless, behind one
internal interface with a provider adapter per AI company:

| Route | Capability | In | Out |
|---|---|---|---|
| `POST /translate` | `translate` | one menu line, Arabic or English | the same line in the other language |
| `POST /extract` | `extractMenu` | one menu photo | a **draft** menu for a human to confirm |

Nothing this worker returns is published. `/extract` produces a draft that goes
into the existing import screen, which queues `item_edits` rows as **pending**;
only an admin approval (`approve_item_edit`, migration 0032) writes live items.
See "The queue" below.

The Flutter app never calls this worker and never holds its secret. The app
calls our backend, the backend calls the worker with the shared secret header.

## Providers

| Adapter | Answers with | State |
|---|---|---|
| `workers-ai` | `@cf/meta/llama-3.1-8b-instruct` (text), `@cf/meta/llama-3.2-11b-vision-instruct` (photo) | on by default, through the AI binding |
| `gemini` | `gemini-4-hydrogen` | built, **switched off** until `GEMINI_API_KEY` exists |

`src/providers/index.ts` is the router. Config decides the order, and every
failure - spent free allowance, rate limit, timeout, an auth error, a reply that
is not JSON - hands the request to the next adapter instead of failing the
vendor's import. Workers AI's free allowance is 10,000 neurons a day and it
stops hard when it is gone, so a mid-day exhaustion falls through rather than
breaking an import.

Every response names the provider that answered and lists what happened to the
others, so the same Arabic menu can be compared provider by provider:

```json
{
  "provider": "workers-ai",
  "model": "@cf/meta/llama-3.2-11b-vision-instruct",
  "attempts": [
    { "provider": "workers-ai", "outcome": "answered", "ms": 4210 },
    { "provider": "gemini", "outcome": "not_configured" }
  ]
}
```

`not_configured` is said out loud, never hidden behind a silent fallback:
`GET /health` lists which adapters are on. Each call is also logged as one JSON
line (`provider_answered` / `provider_failed`) in `wrangler tail`.

### Switching Gemini on

The adapter ships off. To turn it on, Ali creates a Gemini API key in Google AI
Studio and it becomes the Worker secret `GEMINI_API_KEY` (and the repo secret of
the same name, so the deploy job sets it). Nothing else changes: the router
picks it up as the second provider.

Two things only Ali can decide, and the code does not decide them for him:

- **Tier.** Google's free tier row says inputs are "used to improve our
  products"; the paid tier says no. That is whether vendor menu photos may go to
  Gemini at all.
- **Whether Gemini is used for photos at all.** Workers AI answers first by
  config order, so Gemini only sees a photo when Workers AI fails.

The key type matters: since 28 May 2026, new keys from AI Studio are "auth
keys" bound to a service account, and the API rejects unrestricted standard
keys. Egypt is on Google's supported-region list for the API.

## Config

Everything that changes is in `src/config.ts`:

- `PROVIDER_ORDER` - who answers first (`['workers-ai', 'gemini']`).
- `PROVIDERS` - the model ids per adapter, Gemini's base URL and timeout.
- `LIMITS` - characters per translation, items and categories per photo, output
  tokens, the confidence floor, and the image limit.
- The two prompts.

Limits that matter:

| Limit | Value | Where it is enforced |
|---|---|---|
| Image bytes, our hard stop | 2 MB (`LIMITS.image_bytes`) | `/extract` rejects with `413 image_too_large` **before any provider is called** |
| Gemini inline request | 20 MB (`PROVIDERS.gemini.inline_bytes`) | the Gemini adapter refuses before the HTTP call |
| Characters per translation | 600 | `/translate` rejects with `413` |
| Items per photo | 150 | `src/draft.ts` truncates and adds a warning |

## Deploy

`.github/workflows/workers-deploy.yml`:

- **push to `main`** that touches `workers/` deploys `marketak-menu-ai` and runs
  the proof.
- **pull_request from a branch in this repo** deploys
  `marketak-menu-ai-preview` and runs the proof there. A preview deploy can
  never reach the production worker's name or its secret: the job sets
  `WORKER_NAME` from the event, and a step fails the run if a pull request ever
  resolves to the production name.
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

Worker secrets, never files in this repo:

```bash
cd workers/menu-ai
printf '%s' "$INTERNAL_SHARED_SECRET" | npx wrangler secret put INTERNAL_SHARED_SECRET
printf '%s' "$GEMINI_API_KEY"        | npx wrangler secret put GEMINI_API_KEY   # optional
```

The deploy job takes `INTERNAL_SHARED_SECRET` from the optional repo secret
`WORKER_INTERNAL_SECRET`. If that secret is not set, the job generates a fresh
one for that run only and warns in the log: the deploy works, but the backend
cannot know the secret. Ali has to add `WORKER_INTERNAL_SECRET` to the repo
secrets and the same value to the backend before this goes near production.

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
{ "from": "ar", "to": "en", "source": "شاورما فراخ", "translation": "Chicken shawarma",
  "provider": "workers-ai", "model": "@cf/meta/llama-3.1-8b-instruct",
  "attempts": [{ "provider": "workers-ai", "outcome": "answered", "ms": 640 }] }
```

### `/extract`

Request body: the image bytes, `content-type` `image/jpeg`, `image/png` or
`image/webp`, up to 2 MB. The dashboards resize to about 150 KB before upload,
so send the resized file.

```json
{
  "status": "draft",
  "published": false,
  "provider": "workers-ai",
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
  "warnings": [],
  "attempts": [{ "provider": "workers-ai", "outcome": "answered", "ms": 4210 },
               { "provider": "gemini", "outcome": "not_configured" }]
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
  model's own 0 to 1 estimate; `review` is the decision (below 0.7, missing
  text, or an unparsed price). `needs_review` is true when any field is flagged.
- **A line nobody can read is reported, not invented.** It goes in `unreadable`
  with a reason.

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
which provider answered, the translations and the draft, including that no
returned price is missing from the printed menu:

```bash
node test/prove.mjs --url "$WORKER" --secret "$SECRET" --image test/fixtures/menu-ar.png
```

`test/fixtures/menu-ar.png` is **rendered** from
`web/tests/fixtures/menus/plainmenu.csv` by `test/make-fixture.py` (real menu
text and prices, typed from Ali's photos; layout drawn with the repo's Cairo
font). It is a rendered page, not a phone photo: a photo of a real printed menu,
with glare, folds and a cracked screen, is still the test that counts.

## Free tier

- Workers AI: 10,000 neurons a day, reset at 00:00 UTC, requests fail once they
  are used. A 30 item menu is one `/extract` call; a whole menu translated line
  by line is about 30 `/translate` calls.
- Gemini: free tier exists but Google no longer publishes RPM/TPM/RPD numbers;
  they are per project and shown only in AI Studio, and they are not guaranteed.
