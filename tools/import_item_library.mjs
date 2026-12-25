// Build the item library: 41 shelves and 95,339 products, with their photos.
//
// What it does, in the order the plan sets (plan-item-library-v1, section 7):
//
//   1. reads the two files the cleaning pass produced (products and sections);
//   2. drops the stub rows and merges a product that was entered twice with the
//      same picture, and says how many of each;
//   3. uploads each photo to the bucket the menu photos already use, under
//      library/<product id>/<photo id>.webp, skipping anything the manifest says
//      is already there, so a stopped run resumes instead of starting over;
//   4. writes the shelves, then the products and their primary shelf rows, in
//      batches of 500, through the database's own import functions (0327);
//   5. retires what the file no longer lists, closes the run, and reads the
//      counts back. A run that does not land exactly the counts the file says
//      fails, so a green run is evidence and not just a job colour.
//
// Idempotent by construction: a product is matched on its code, so a second run
// updates instead of duplicating, and an unchanged row is not written at all.
// The database is the guard (0327), not this script.
//
// The target is named, never inferred. LIBRARY_IMPORT_TARGET says which project
// this run is for - "test" or "production" - and the resolved project ref must
// be exactly that one: a run that says "test" and resolves to production
// refuses, and a run that says "production" and resolves to anything else
// refuses too. Either word is a sentence someone has to type, and neither can be
// reached by leaving a box empty.
//
// Usage:
//   LIBRARY_IMPORT_TARGET=test SUPABASE_DB_URL='postgres://…' \
//   R2_ACCESS_KEY_ID=… R2_SECRET_ACCESS_KEY=… CLOUDFLARE_ACCOUNT_ID=… \
//   node tools/import_item_library.mjs --products products.csv --sections sections.csv
//
//   node tools/import_item_library.mjs --products … --sections … --dry-run
//
// --dry-run reads and checks the files, prints what it would write and how many
// photos it would upload, and touches neither the database nor the bucket.
import { createHash } from 'node:crypto'
import { execFileSync } from 'node:child_process'
import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { tmpdir } from 'node:os'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const REPO = resolve(HERE, '..')

const arg = (name, fallback = null) => {
  const i = process.argv.indexOf(`--${name}`)
  if (i === -1) return fallback
  const next = process.argv[i + 1]
  return next && !next.startsWith('--') ? next : true
}
const DRY = process.argv.includes('--dry-run')
const PRODUCTS = arg('products')
const SECTIONS = arg('sections')
const BATCH = Number(arg('batch', 500))
const MANIFEST = resolve(arg('manifest', join(HERE, '.item_library_manifest.json')))
const PHOTO_DIR = arg('photo-dir') // optional: a folder of webp files instead of a zip
const SUMMARY = resolve(arg('summary', '/tmp/item-library-summary.json'))
// a file that is much shorter than the library switches off most of it; that is
// a bad download unless someone says it is real
const ALLOW_SHRINK = process.argv.includes('--allow-shrink')

if (!PRODUCTS || !SECTIONS) {
  console.error('usage: node tools/import_item_library.mjs --products FILE --sections FILE [--dry-run]')
  process.exit(2)
}

// The names the cleaning pass called stubs: a product whose name is one of
// these is not a product. Plan section 11 names five of them and says ten rows;
// the file holds eight, which is the count the run report carries.
const STUBS = new Set(['حذف', 'زى', 'مش', '-', 'g5'])

// ---------------------------------------------------------------------------
// the fold the database folds with (menu_search_key, 0052)
// ---------------------------------------------------------------------------
function fold(text) {
  return (text ?? '')
    .toLowerCase()
    .replace(/[\u064B-\u065F\u0670\u0640]/g, '')
    .replace(/[أإآٱةىؤئ]/g, (c) => ({ 'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', 'ة': 'ه', 'ى': 'ي', 'ؤ': 'و', 'ئ': 'ي' }[c]))
    .replace(/\s+/g, ' ')
    .trim()
}

/** RFC 4180: quoted fields, doubled quotes inside them, newlines inside them. */
function parseCsv(text) {
  const rows = []
  let row = []
  let field = ''
  let quoted = false
  for (let i = 0; i < text.length; i += 1) {
    const c = text[i]
    if (quoted) {
      if (c === '"') {
        if (text[i + 1] === '"') { field += '"'; i += 1 } else { quoted = false }
      } else field += c
      continue
    }
    if (c === '"') { quoted = true; continue }
    if (c === ',') { row.push(field); field = ''; continue }
    if (c === '\r') continue
    if (c === '\n') { row.push(field); rows.push(row); row = []; field = ''; continue }
    field += c
  }
  if (field !== '' || row.length) { row.push(field); rows.push(row) }
  return rows
}

function readTable(path) {
  const rows = parseCsv(readFileSync(path, 'utf8'))
  const header = rows.shift()
  const bad = rows.findIndex((r) => r.length !== header.length)
  if (bad !== -1) {
    // dropping these silently is how a bad download ends with an empty file and
    // a library retired on the strength of it
    throw new Error(`${path}: row ${bad + 2} has ${rows[bad].length} fields where the header has ${header.length}`)
  }
  return rows.map((r) => Object.fromEntries(header.map((h, i) => [h, r[i]])))
}

// ---------------------------------------------------------------------------
// the plan's shelves, and the products on them
// ---------------------------------------------------------------------------
const slug = (name) => String(name ?? '').toLowerCase()
  .replace(/&/g, ' and ').replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '')

const sectionRows = readTable(SECTIONS)
const sections = sectionRows.map((s, i) => ({
  code: slug(s.section_en),
  name: { ar: s.section_ar, en: s.section_en },
  sort_order: i + 1,
  is_active: true,
}))
const sectionByEnglish = new Map(sections.map((s) => [s.name.en, s]))
const sectionByArabic = new Map(sections.map((s) => [s.name.ar, s]))

const productRows = readTable(PRODUCTS)
const seen = new Set()
const products = []
let stubs = 0
let duplicates = 0
for (const r of productRows) {
  const ar = (r.name_ar ?? '').trim()
  if (STUBS.has(ar.toLowerCase())) { stubs += 1; continue }
  const section = sectionByEnglish.get((r.section_en ?? '').trim()) ?? sectionByArabic.get((r.section_ar ?? '').trim())
  if (!section) throw new Error(`product ${r.product_id} names a shelf that is not in the sections file: ${r.section_en}`)
  // the natural key the plan enforces: folded name plus photo. Two rows with
  // both the same are one product entered twice.
  const key = `${fold(ar)}\u0000${r.photo_file}`
  if (seen.has(key)) { duplicates += 1; continue }
  seen.add(key)
  const hint = (r.price_hint_egp ?? '').trim()
  products.push({
    code: r.product_id.trim(),
    name: ar && (r.name_en ?? '').trim() ? { ar, en: r.name_en.trim() } : { ar },
    size_text: null,
    price_hint: hint === '' ? null : Math.round(Number(hint) * 100),
    source_shops: Number(r.shops_with_it || 0),
    english_status: (r.english_status ?? 'ok').trim() || 'ok',
    size_stated: (r.size_stated ?? '').trim() === 'yes',
    flags: (r.flags ?? '').split(';').map((f) => f.trim()).filter(Boolean),
    shelf_code: section.code,
    photo_file: r.photo_file.trim(),
  })
}

function uuid() {
  return crypto.randomUUID()
}

function photoBytes(photoFile) {
  if (!PHOTO_DIR) return null
  return readFileSync(join(PHOTO_DIR, photoFile))
}

// Two doors to the same bucket, and the one that is used depends on what the
// environment holds:
//
//   * the Cloudflare API, with CLOUDFLARE_API_TOKEN and CLOUDFLARE_ACCOUNT_ID.
//     This is the route `wrangler r2 object put --remote` takes under the hood:
//     one HTTPS PUT per object to
//     /accounts/<id>/r2/buckets/<bucket>/objects/<key>. Calling it directly
//     instead of through wrangler is what makes it fast - no node process per
//     object, and the connections are reused. The token needs "Workers R2
//     Storage: Edit"; an Object Read & Write token answers 403.
//   * the S3 API, with R2_ACCESS_KEY_ID and R2_SECRET_ACCESS_KEY, signed by
//     curl. Kept because map-tiles.yml uses the same pair for its uploads.
//
// A door is a pair of calls - put and get - so nothing above has to know which
// one is in use, and a GET goes out the same way a PUT does.
const R2_BUCKET_NAME = process.env.R2_BUCKET || 'marketak-menu-photos'
// the API root is a variable so a test can point it at a local stand-in
const CF_API = (process.env.CLOUDFLARE_API_BASE || 'https://api.cloudflare.com/client/v4').replace(/\/+$/, '')
const CONCURRENCY = Number(process.env.LIBRARY_UPLOAD_CONCURRENCY || 12)
const RETRIES = [0, 1000, 3000]

// Cloudflare's API answers 429 once one user has made 1,200 requests in five
// minutes, and a 56,882-photo run reaches that in seventy seconds at full
// speed: the sample never could, the full run always does (run 51699602323
// died there after about 1,200 uploads). So the door paces itself under the
// window instead of discovering it - a token bucket of UPLOADS_PER_WINDOW per
// WINDOW_MS - and when a 429 arrives anyway it waits the window out, for as
// long as Cloudflare says or a growing minute when it does not, then carries
// on. A rate limit is a wait, not a failure; a 404 still is a failure.
const WINDOW_MS = Number(process.env.LIBRARY_UPLOAD_WINDOW_MS || 5 * 60 * 1000)
const UPLOADS_PER_WINDOW = Number(process.env.LIBRARY_UPLOADS_PER_WINDOW || 1100)
const RATE_LIMIT_ATTEMPTS = Number(process.env.LIBRARY_RATE_LIMIT_ATTEMPTS || 40)

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))

const windowStamps = []
let pausedUntil = 0
let pauses = 0
let lastPauseAt = 0

/** Holds the pool under the window: never more than UPLOADS_PER_WINDOW a WINDOW_MS. */
async function pace() {
  for (;;) {
    const now = Date.now()
    if (now < pausedUntil) {
      await sleep(pausedUntil - now)
      continue
    }
    while (windowStamps.length > 0 && now - windowStamps[0] >= WINDOW_MS) windowStamps.shift()
    if (windowStamps.length < UPLOADS_PER_WINDOW) {
      windowStamps.push(now)
      return
    }
    await sleep(windowStamps[0] + WINDOW_MS - now + 100)
  }
}

/**
 * The pause a 429 asks for: Cloudflare's Retry-After when it names one, else a
 * minute that doubles while the limit keeps answering, capped so a bad day
 * cannot park the run for hours.
 */
function noteRateLimit(response) {
  if (Date.now() - lastPauseAt > WINDOW_MS) pauses = 0
  pauses += 1
  lastPauseAt = Date.now()
  const named = Number(response.headers.get('retry-after'))
  const wait = Number.isFinite(named) && named > 0
    ? Math.min(named * 1000, 30 * 60 * 1000)
    : Math.min(60_000 * 2 ** (pauses - 1), 15 * 60 * 1000)
  pausedUntil = Math.max(pausedUntil, lastPauseAt + wait)
  return wait
}

function cfDoor() {
  const token = process.env.CLOUDFLARE_API_TOKEN
  const account = process.env.CLOUDFLARE_ACCOUNT_ID
  if (!token || !account) return null
  const base = `${CF_API}/accounts/${account}/r2/buckets/${R2_BUCKET_NAME}/objects`
  const auth = { Authorization: `Bearer ${token}` }
  return {
    name: 'cloudflare api',
    async put(key, bytes, contentType) {
      const path = key.split('/').map(encodeURIComponent).join('/')
      const res = await fetch(`${base}/${path}`, {
        method: 'PUT', headers: { ...auth, 'Content-Type': contentType }, body: bytes,
      })
      if (!res.ok) {
        const text = (await res.text()).slice(0, 300)
        const error = new Error(`cloudflare api PUT ${key} answered ${res.status}: ${text}`)
        error.status = res.status
        // 429 is the window, and 503 with a Retry-After is the same answer in
        // a different coat: both are waited out, not failed on
        if (res.status === 429 || (res.status === 503 && res.headers.get('retry-after'))) {
          error.rateLimited = true
          error.waitMs = noteRateLimit(res)
        }
        throw error
      }
    },
    async get(key) {
      const path = key.split('/').map(encodeURIComponent).join('/')
      const res = await fetch(`${base}/${path}`, { headers: auth })
      if (!res.ok) {
        const error = new Error(`cloudflare api GET ${key} answered ${res.status}`)
        error.status = res.status
        throw error
      }
      return Buffer.from(await res.arrayBuffer())
    },
  }
}

function s3Door() {
  const endpoint = process.env.R2_ENDPOINT
    || (process.env.CLOUDFLARE_ACCOUNT_ID
      ? `https://${process.env.CLOUDFLARE_ACCOUNT_ID}.r2.cloudflarestorage.com` : '')
  const id = process.env.R2_ACCESS_KEY_ID
  const secret = process.env.R2_SECRET_ACCESS_KEY
  if (!endpoint || !id || !secret) return null
  const call = (method, key, body, contentType) => {
    const url = `${endpoint.replace(/\/+$/, '')}/${R2_BUCKET_NAME}/${key}`
    const out = join(tmpdir(), `r2-${process.pid}-${Math.random().toString(36).slice(2)}`)
    const args = [
      '--silent', '--show-error', '--max-time', '120',
      '--aws-sigv4', 'aws:amz:auto:s3',
      '--user', `${id}:${secret}`,
      '-X', method,
      '-H', `Content-Type: ${contentType}`,
      '--output', out,
      '--write-out', '%{http_code}',
    ]
    if (body) args.push('--data-binary', '@-')
    args.push(url)
    const code = Number(execFileSync('curl', args, { input: body, stdio: ['pipe', 'pipe', 'pipe'] }).toString().trim())
    const data = existsSync(out) ? readFileSync(out) : Buffer.alloc(0)
    if (existsSync(out)) rmSync(out)
    if (!Number.isFinite(code) || code >= 400) {
      const error = new Error(`s3 ${method} ${key} answered ${code || 'nothing'}`)
      error.status = code
      throw error
    }
    return data
  }
  return {
    name: 's3',
    put: (key, bytes, contentType) => call('PUT', key, bytes, contentType),
    get: (key) => call('GET', key, null, 'application/json'),
  }
}

// resolved on the first call, not at load: a dry run reads the files and
// touches nothing, so it must not need a credential to start
let chosenDoor = null
function door() {
  if (!chosenDoor) {
    chosenDoor = cfDoor() || s3Door()
    if (!chosenDoor) {
      throw new Error('no upload door is configured: set CLOUDFLARE_API_TOKEN and CLOUDFLARE_ACCOUNT_ID, or R2_ACCESS_KEY_ID and R2_SECRET_ACCESS_KEY')
    }
    console.log(`uploads go through the ${chosenDoor.name} door, ${CONCURRENCY} at a time, paced at ${UPLOADS_PER_WINDOW} per ${Math.round(WINDOW_MS / 60000)} minutes`)
  }
  return chosenDoor
}

// three attempts, a short backoff: one transient 500 at minute eighty of a
// 57,000-upload run must not end the run, and a PUT is idempotent. A rate
// limit is the exception: it gets RATE_LIMIT_ATTEMPTS, each one after the
// pause the 429 asked for, because a five-minute window is not a hiccup.
async function withRetry(what, fn) {
  for (let attempt = 0; ; attempt += 1) {
    if (attempt < RETRIES.length && RETRIES[attempt]) await sleep(RETRIES[attempt])
    try {
      return await fn()
    } catch (e) {
      // a 404 is an answer, not a hiccup: retrying it only wastes the backoff
      if (e.status === 404) throw e
      const next = attempt + 1
      if (e.rateLimited && next < RATE_LIMIT_ATTEMPTS) {
        const wait = Math.max(0, pausedUntil - Date.now())
        console.error(`${what}: ${e.message}, waiting ${Math.round(wait / 1000)}s out the window`)
        if (wait > 0) await sleep(wait)
        continue
      }
      if (next >= RETRIES.length) throw e
      console.error(`${what}: ${e.message}, trying again`)
    }
  }
}

// the gate is inside the attempt, not before the retry loop: a 429 pauses the
// pool (pausedUntil), and a retry that skipped the gate would go straight back
// at Cloudflare and burn all forty attempts in the seconds the window lasts
const uploadOne = (key, bytes) =>
  withRetry(`photo ${key}`, async () => {
    await pace()
    return door().put(key, bytes, 'image/webp')
  })
const fetchOne = (key) => withRetry(`manifest ${key}`, () => door().get(key))

const MANIFEST_KEY = 'library/manifest.json'
const manifest = {}

async function saveManifest() {
  mkdirSync(dirname(MANIFEST), { recursive: true })
  writeFileSync(MANIFEST, JSON.stringify(manifest, null, 0))
  try {
    await withRetry(`manifest PUT ${MANIFEST_KEY}`, () => door().put(MANIFEST_KEY, Buffer.from(JSON.stringify(manifest)), 'application/json'))
  } catch (e) {
    console.error(`manifest: could not write ${MANIFEST_KEY} (${e.message}); the local copy still resumes this run`)
  }
}

async function loadManifest() {
  if (existsSync(MANIFEST)) Object.assign(manifest, JSON.parse(readFileSync(MANIFEST, 'utf8')))
  try {
    const body = await fetchOne(MANIFEST_KEY)
    Object.assign(manifest, JSON.parse(body.toString('utf8')))
    console.log(`manifest: ${Object.keys(manifest).length} photos already in the bucket`)
  } catch (e) {
    // only a genuine 404 is "there is no manifest yet". A 403 or a 500 read as
    // an empty manifest would re-upload every photo under new ids.
    if (e.status !== 404) {
      throw new Error(`the bucket would not answer for ${MANIFEST_KEY}: ${e.message}. Nothing was uploaded.`)
    }
    console.log('manifest: none in the bucket yet, so this is a first run')
  }
}

// ---------------------------------------------------------------------------
// run
// ---------------------------------------------------------------------------
const sha = createHash('sha256').update(readFileSync(PRODUCTS)).digest('hex')
const summary = {
  file_products: productRows.length,
  stubs_dropped: stubs,
  duplicates_merged: duplicates,
  products: products.length,
  sections: sections.length,
  photos_distinct: new Set(products.map((p) => p.photo_file)).size,
}

// A file that parses to nothing is a broken download, not an empty library, and
// retiring 95,000 rows on the strength of it is the one mistake this script must
// never make. This runs before the dry run too, so a bad file is caught early.
if (products.length === 0) {
  console.error(`refusing: ${PRODUCTS} parsed to zero products`)
  process.exit(1)
}

if (DRY) {
  console.log(JSON.stringify({ ...summary, dry_run: true }, null, 2))
  process.exit(0)
}

const TARGET = process.env.LIBRARY_IMPORT_TARGET
if (TARGET !== 'test' && TARGET !== 'production') {
  console.error('refusing: LIBRARY_IMPORT_TARGET must be "test" or "production"')
  process.exit(2)
}
// fail closed: an unset production ref is not a pass, it is a guard that cannot
// answer, and a run that cannot prove which project it holds does not run
if (!process.env.SUPABASE_PROD_PROJECT_REF) {
  console.error('refusing: SUPABASE_PROD_PROJECT_REF is not set, so this run cannot prove which project it holds')
  process.exit(2)
}
const RESOLVED_REF = process.env.SUPABASE_PROJECT_REF
// an empty ref used to pass the test branch (nothing equals production when you
// are nothing) and fail later at the connection; it fails here instead
if (!RESOLVED_REF) {
  console.error('refusing: SUPABASE_PROJECT_REF is empty, so this run cannot say which project it holds')
  process.exit(2)
}
if (TARGET === 'test' && RESOLVED_REF === process.env.SUPABASE_PROD_PROJECT_REF) {
  console.error('refusing: this run names the test project and the resolved project ref is the production one')
  process.exit(2)
}
if (TARGET === 'production' && RESOLVED_REF !== process.env.SUPABASE_PROD_PROJECT_REF) {
  console.error('refusing: this run names production and the resolved project ref is not the production one')
  process.exit(2)
}
console.log(`target: the ${TARGET} project ${RESOLVED_REF}`)

const started = Date.now()

// ---------------------------------------------------------------------------
// the photos: one upload per distinct file, not one per product
// ---------------------------------------------------------------------------
// 94,772 products share 56,888 photo files. A queue built from products would
// upload the same bytes 37,884 times under 37,884 keys; the queue is therefore
// keyed by the file, and every product that names it gets that one key.
await loadManifest()
const keyOfFile = new Map()
for (const [file, entry] of Object.entries(manifest)) keyOfFile.set(file, entry.key)

const pending = new Map()
for (const p of products) {
  if (keyOfFile.has(p.photo_file) || pending.has(p.photo_file)) continue
  const known = manifest[p.photo_file]
  // the product id names the folder, so a photo can be joined back to a row
  const productId = known?.product_id ?? uuid()
  pending.set(p.photo_file, `library/${productId}/${uuid()}.webp`)
}

const sample = Number(arg('photos-sample', 0))
const files = [...pending.keys()]
const queue = sample > 0 ? files.slice(0, sample) : files
console.log(`photos: ${files.length} distinct files to upload, ${keyOfFile.size} already in the bucket`
  + (sample > 0 ? `, stopping after ${queue.length} for this sample run` : ''))

const photoStarted = Date.now()
let uploaded = 0
let uploadedBytes = 0
let next = 0

async function worker() {
  for (;;) {
    const i = next
    next += 1
    if (i >= queue.length) return
    const file = queue[i]
    // read inside the pool, one file at a time per worker: 56,888 photos is
    // about 1.3 GB and holding them all in memory would be a way to fail at
    // the end of a long run
    const bytes = photoBytes(file)
    if (!bytes) {
      throw new Error(`the photo ${file} is not on disk; pass --photo-dir or unpack the catalog zip`)
    }
    const key = pending.get(file)
    await uploadOne(key, bytes)
    manifest[file] = { product_id: key.split('/')[1], key }
    keyOfFile.set(file, key)
    uploaded += 1
    uploadedBytes += bytes.length
    if (uploaded % 2000 === 0) {
      await saveManifest()
      const rate = uploaded / ((Date.now() - photoStarted) / 1000)
      console.log(`photos: ${uploaded}/${queue.length} uploaded, ${(uploadedBytes / 1e6).toFixed(1)} MB, ${rate.toFixed(1)}/s`)
    }
  }
}

await Promise.all(Array.from({ length: Math.min(CONCURRENCY, Math.max(queue.length, 1)) }, worker))
await saveManifest()
for (const p of products) p.photo_key = keyOfFile.get(p.photo_file) ?? null
const photoSeconds = (Date.now() - photoStarted) / 1000
const photoRate = uploaded / Math.max(photoSeconds, 0.001)

if (sample > 0) {
  // a sample run proves the door and measures the rate; it writes no rows
  const out = {
    sample: true, photos_uploaded: uploaded, photo_bytes: uploadedBytes,
    photo_seconds: Number(photoSeconds.toFixed(1)), photos_per_second: Number(photoRate.toFixed(2)),
    distinct_files: files.length,
    projected_seconds_for_the_rest: Math.round((files.length - uploaded) / Math.max(photoRate, 0.001)),
  }
  writeFileSync(SUMMARY, JSON.stringify(out, null, 2))
  console.log(JSON.stringify(out, null, 2))
  process.exit(0)
}


// ---------------------------------------------------------------------------
// the database, through the functions 0327 owns
// ---------------------------------------------------------------------------
function connection() {
  if (process.env.SUPABASE_DB_URL) return process.env.SUPABASE_DB_URL
  // supabase_conn.sh exports PGPASSWORD into its own shell, and that shell ends
  // when the call returns; the psql calls below run in this process, so the
  // password has to be here too. Without this, run 51700935800 uploaded all
  // 56,582 photos and then could not write a single row: psql prompted, nothing
  // answered, "password authentication failed for user postgres".
  if (process.env.SUPABASE_DB_PASSWORD) process.env.PGPASSWORD = process.env.SUPABASE_DB_PASSWORD
  return execFileSync('bash', ['-lc', 'source tools/supabase_conn.sh'], {
    cwd: REPO, encoding: 'utf8', env: process.env,
  }).trim()
}

const dollars = (value) => `$lib$${JSON.stringify(value)}$lib$`
// a plain string, not JSON: dollars() runs JSON.stringify, so a filename or a
// uuid arrives with its quotes on and Postgres reads them as part of the value
// (run 51733820197: invalid input syntax for type uuid: ""0981838f-..."")
const literal = (value) => `$lib$${value}$lib$`

// The SQL goes in on stdin, never as an argument: Linux caps one argument at
// 131,072 bytes, and a batch of 500 real products is about 178,000 while the
// retire call with every code is over a megabyte. -f - reads the statement from
// stdin, where there is no such cap.
function psql(conn, sql) {
  return execFileSync('psql', [conn, '-v', 'ON_ERROR_STOP=1', '-q', '-t', '-A', '-f', '-'], {
    input: sql, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024,
  }).trim()
}

let conn = null
const db = () => (conn ??= connection())

// 2. the rows, in batches
const runId = JSON.parse(psql(db(), `select to_jsonb(library_import_start(${literal('products.csv')}, ${literal(sha)}))`))
let added = 0
let updated = 0
let unchanged = 0
for (let i = 0; i < sections.length; i += BATCH) {
  const batch = sections.slice(i, i + BATCH)
  psql(db(), `select library_import_apply(${literal(runId)}::uuid, ${dollars(batch)}::jsonb, '[]'::jsonb)`)
}
for (let i = 0; i < products.length; i += BATCH) {
  const batch = products.slice(i, i + BATCH).map(({ photo_file, ...rest }) => rest)
  const out = JSON.parse(psql(db(), `select library_import_apply(${literal(runId)}::uuid, '[]'::jsonb, ${dollars(batch)}::jsonb)`))
  added += out.added; updated += out.updated; unchanged += out.unchanged
  if ((i / BATCH) % 20 === 0) console.log(`rows: ${i + batch.length}/${products.length} (added ${added}, updated ${updated}, unchanged ${unchanged})`)
}

// 3. retire, close, and read the counts back
const retired = JSON.parse(psql(db(), `select library_import_retire(${literal(runId)}::uuid, ${dollars(products.map((p) => p.code))}::jsonb, ${dollars(sections.map((s) => s.code))}::jsonb, ${ALLOW_SHRINK})`))
psql(db(), `select library_import_finish(${literal(runId)}::uuid, ${dollars({ skipped: stubs + duplicates, photos_uploaded: uploaded, photo_bytes: uploadedBytes })}::jsonb)`)

const counts = psql(db(), `select json_build_object(
  'sections', (select count(*) from library_sections),
  'products', (select count(*) from library_products),
  'primary', (select count(*) from library_product_sections where is_primary),
  'photos', (select count(*) from library_products where is_active and photo_key is not null),
  'active', (select count(*) from library_products where is_active),
  'size', pg_size_pretty(pg_total_relation_size('library_products'))
)`)
console.log(counts)
const got = JSON.parse(counts)
// only the active rows are the library: a retired product is still a row, and
// still counts as a row that must have a shelf
const want = { products: products.length, active: products.length }
const wrong = Object.entries(want).filter(([k, v]) => got[k] !== v)
if (wrong.length) {
  console.error(`the import did not land as written: ${wrong.map(([k, v]) => `${k} expected ${v} got ${got[k]}`).join(', ')}`)
  process.exit(1)
}
// Its own file, not stdout: stdout carries progress lines, and a caller that
// pipes them into jq reads the wrong thing.
const result = {
  run: runId,
  ...summary,
  shelves: sections.length,
  products_with_photo: products.filter((p) => p.photo_key).length,
  added, updated, unchanged,
  retired_products: retired.products,
  retired_sections: retired.sections,
  photos_uploaded: uploaded,
  photo_bytes: uploadedBytes,
  photo_seconds: Number(photoSeconds.toFixed(1)),
  rows_seconds: Number(((Date.now() - started) / 1000 - photoSeconds).toFixed(1)),
}
writeFileSync(SUMMARY, JSON.stringify(result, null, 2))
console.log(JSON.stringify(result, null, 2))
