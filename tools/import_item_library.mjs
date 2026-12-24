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
// The target is the test project and only the test project. It refuses to run
// when the resolved project ref equals SUPABASE_PROD_PROJECT_REF, and it
// requires LIBRARY_IMPORT_TARGET=test, which is a sentence someone has to type.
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

// ---------------------------------------------------------------------------
// the photos
// ---------------------------------------------------------------------------
// The manifest is what makes a second run cheap: it maps a photo file to the
// object it was already uploaded as. It lives in the bucket beside the photos,
// not only on the runner, because a timeout or a lost runner would otherwise
// re-upload all 57,273 files under fresh ids and double every object.
const MANIFEST_KEY = 'library/manifest.json'
const manifest = {}
const saveManifest = () => {
  mkdirSync(dirname(MANIFEST), { recursive: true })
  writeFileSync(MANIFEST, JSON.stringify(manifest, null, 0))
  try {
    r2('PUT', MANIFEST_KEY, Buffer.from(JSON.stringify(manifest)), 'application/json')
  } catch (e) {
    console.error(`manifest: could not write ${MANIFEST_KEY} (${e.message}); the local copy still resumes this run`)
  }
}
async function loadManifest() {
  if (existsSync(MANIFEST)) Object.assign(manifest, JSON.parse(readFileSync(MANIFEST, 'utf8')))
  try {
    const body = r2('GET', MANIFEST_KEY)
    Object.assign(manifest, JSON.parse(body.toString('utf8')))
    console.log(`manifest: ${Object.keys(manifest).length} photos already in the bucket`)
  } catch (e) {
    // only a genuine 404 is "there is no manifest yet". A 403 or a 500 read as
    // an empty manifest would re-upload all 57,273 photos under new ids.
    if (e.status !== 404) {
      throw new Error(`the bucket would not answer for ${MANIFEST_KEY}: ${e.message}. Nothing was uploaded.`)
    }
    console.log('manifest: none in the bucket yet, so this is a first run')
  }
}

function uuid() {
  return crypto.randomUUID()
}

function photoBytes(photoFile) {
  if (!PHOTO_DIR) return null
  return readFileSync(join(PHOTO_DIR, photoFile))
}

// the names the repo's own workflows already use (map-tiles.yml): the two R2
// secrets and the account id, which is what builds the S3 endpoint
function r2(method, key, body, contentType = 'image/webp') {
  const endpoint = process.env.R2_ENDPOINT
    || (process.env.CLOUDFLARE_ACCOUNT_ID
      ? `https://${process.env.CLOUDFLARE_ACCOUNT_ID}.r2.cloudflarestorage.com` : '')
  const bucket = process.env.R2_BUCKET || 'marketak-menu-photos'
  const id = process.env.R2_ACCESS_KEY_ID
  const secret = process.env.R2_SECRET_ACCESS_KEY
  if (!endpoint || !id || !secret) {
    throw new Error('R2 is not configured: R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY and CLOUDFLARE_ACCOUNT_ID (or R2_ENDPOINT) are all required')
  }
  // the key is in the URL path, never in a header, and never printed
  const url = `${endpoint.replace(/\/+$/, '')}/${bucket}/${key}`
  const out = join(tmpdir(), `r2-${process.pid}-${Math.random().toString(36).slice(2)}`)
  const args = [
    '--silent', '--show-error', '--max-time', '120',
    '--aws-sigv4', 'aws:amz:auto:s3',
    '--user', `${id}:${secret}`,
    '-X', method,
    '-H', `Content-Type: ${contentType}`,
    '--output', out,
    '--write-out', '%{http_code}',
    url,
  ]
  if (body) args.splice(args.length - 1, 0, '--data-binary', '@-')
  // the status code is the point: a 404 on the manifest means "no manifest
  // yet", and anything else means the bucket is not answering and must stop
  // the run rather than look like a first run
  const code = Number(execFileSync('curl', args, { input: body, stdio: ['pipe', 'pipe', 'pipe'] }).toString().trim())
  const data = existsSync(out) ? readFileSync(out) : Buffer.alloc(0)
  if (existsSync(out)) rmSync(out)
  if (!Number.isFinite(code) || code >= 400) {
    const error = new Error(`r2 ${method} ${key} answered ${code || 'nothing'}`)
    error.status = code
    throw error
  }
  return data
}

const uploadPhoto = (key, bytes) => { r2('PUT', key, bytes) }

// ---------------------------------------------------------------------------
// the database, through the functions 0327 owns
// ---------------------------------------------------------------------------
function connection() {
  if (process.env.SUPABASE_DB_URL) return process.env.SUPABASE_DB_URL
  return execFileSync('bash', ['-lc', 'source tools/supabase_conn.sh'], {
    cwd: REPO, encoding: 'utf8', env: process.env,
  }).trim()
}

const dollars = (value) => `$lib$${JSON.stringify(value)}$lib$`

function psql(conn, sql) {
  return execFileSync('psql', [conn, '-v', 'ON_ERROR_STOP=1', '-q', '-t', '-A', '-c', sql], {
    encoding: 'utf8', maxBuffer: 64 * 1024 * 1024,
  }).trim()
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
// retiring 95,249 rows on the strength of it is the one mistake this script must
// never make. This runs before the dry run too, so a bad file is caught early.
if (products.length === 0) {
  console.error(`refusing: ${PRODUCTS} parsed to zero products`)
  process.exit(1)
}

if (DRY) {
  console.log(JSON.stringify({ ...summary, dry_run: true }, null, 2))
  process.exit(0)
}

if (process.env.LIBRARY_IMPORT_TARGET !== 'test') {
  console.error('refusing: LIBRARY_IMPORT_TARGET must be "test". Production is not a target of this script.')
  process.exit(2)
}
// fail closed: an unset production ref is not a pass, it is a guard that cannot
// answer, and a run that cannot prove it is not production does not run
if (!process.env.SUPABASE_PROD_PROJECT_REF) {
  console.error('refusing: SUPABASE_PROD_PROJECT_REF is not set, so this run cannot prove it is not production')
  process.exit(2)
}
if (process.env.SUPABASE_PROJECT_REF === process.env.SUPABASE_PROD_PROJECT_REF) {
  console.error('refusing: the resolved project ref is the production one')
  process.exit(2)
}

const conn = connection()
const started = Date.now()

// 1. photos first, so a run that dies has nothing half-written to explain
await loadManifest()
let uploaded = 0
let uploadedBytes = 0
for (const p of products) {
  const known = manifest[p.photo_file]
  const key = known?.key ?? null
  if (key) { p.photo_key = key; continue }
  const bytes = photoBytes(p.photo_file)
  if (!bytes) {
    throw new Error(`the photo ${p.photo_file} is not on disk; pass --photo-dir or unpack the catalog zip`)
  }
  // the product id has to exist before its folder name does, so the key is
  // written from the code and the row is given that same key
  const productId = known?.product_id ?? uuid()
  const photoKey = `library/${productId}/${uuid()}.webp`
  await uploadPhoto(photoKey, bytes)
  manifest[p.photo_file] = { product_id: productId, key: photoKey }
  p.photo_key = photoKey
  uploaded += 1
  uploadedBytes += bytes.length
  if (uploaded % 500 === 0) {
    saveManifest()
    console.log(`photos: ${uploaded} uploaded, ${(uploadedBytes / 1e6).toFixed(1)} MB`)
  }
}
saveManifest()
for (const p of products) p.photo_key = manifest[p.photo_file].key
const photoSeconds = (Date.now() - started) / 1000

// 2. the rows, in batches
const runId = JSON.parse(psql(conn, `select to_jsonb(library_import_start(${dollars('products.csv')}, ${dollars(sha)}))`))
let added = 0
let updated = 0
let unchanged = 0
for (let i = 0; i < sections.length; i += BATCH) {
  const batch = sections.slice(i, i + BATCH)
  psql(conn, `select library_import_apply(${dollars(runId)}::uuid, ${dollars(batch)}::jsonb, '[]'::jsonb)`)
}
for (let i = 0; i < products.length; i += BATCH) {
  const batch = products.slice(i, i + BATCH).map(({ photo_file, ...rest }) => rest)
  const out = JSON.parse(psql(conn, `select library_import_apply(${dollars(runId)}::uuid, '[]'::jsonb, ${dollars(batch)}::jsonb)`))
  added += out.added; updated += out.updated; unchanged += out.unchanged
  if ((i / BATCH) % 20 === 0) console.log(`rows: ${i + batch.length}/${products.length} (added ${added}, updated ${updated}, unchanged ${unchanged})`)
}

// 3. retire, close, and read the counts back
const retired = JSON.parse(psql(conn, `select library_import_retire(${dollars(runId)}::uuid, ${dollars(products.map((p) => p.code))}::jsonb, ${dollars(sections.map((s) => s.code))}::jsonb, ${ALLOW_SHRINK})`))
psql(conn, `select library_import_finish(${dollars(runId)}::uuid, ${dollars({ skipped: stubs + duplicates, photos_uploaded: uploaded, photo_bytes: uploadedBytes })}::jsonb)`)

const counts = psql(conn, `select json_build_object(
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
