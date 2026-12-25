#!/usr/bin/env node
// Does every picture the library promises actually exist?
//
// Read-only, both sides. It lists the objects under library/ in the R2 bucket
// through the Cloudflare API (the same bucket the import uploads to), reads the
// photo keys the database holds from a CSV a psql step writes, and reports the
// difference. It writes nothing, deletes nothing and changes no row: the restore
// is a separate run, after a person has seen this list.
//
//   node tools/reconcile_library_photos.mjs /tmp/library-keys.csv
//
// The CSV is one row per library product, written by the psql step in
// .github/workflows/library-photos-reconcile.yml:
//   id,code,photo_key,section_code,section_en,section_ar,is_active,created_month
//
// Env: CLOUDFLARE_API_TOKEN, CLOUDFLARE_ACCOUNT_ID, R2_BUCKET (default
// marketak-menu-photos).
//
// What it prints, in this order, because the shape of the answer is the point:
//   1. the counts - products, products holding a key, objects in the bucket,
//      keys with no object, objects with no key, products with no key at all
//   2. the missing keys grouped by shelf, by month the product was created, and
//      by active/retired
//   3. the objects no product points at, grouped by the product folder they sit
//      under, which is the other direction of the same question
// A key with no object and an object with no key are different problems, and
// the two counts are kept apart on purpose.

import fs from 'node:fs'

const CF_API = (process.env.CLOUDFLARE_API_BASE || 'https://api.cloudflare.com/client/v4').replace(/\/+$/, '')
const BUCKET = process.env.R2_BUCKET || 'marketak-menu-photos'
const TOKEN = (process.env.CLOUDFLARE_API_TOKEN || '').trim()
const ACCOUNT = (process.env.CLOUDFLARE_ACCOUNT_ID || '').trim()

const fail = (message) => {
  console.error(`reconcile: ${message}`)
  process.exit(1)
}

if (!TOKEN || !ACCOUNT) fail('CLOUDFLARE_API_TOKEN and CLOUDFLARE_ACCOUNT_ID are required')
const csvPath = process.argv[2]
if (!csvPath || !fs.existsSync(csvPath)) fail('usage: node tools/reconcile_library_photos.mjs <keys.csv>')

/** Every object under library/, following the API's cursor. */
async function listLibraryObjects() {
  const keys = new Map()
  let cursor = null
  let pages = 0
  for (;;) {
    const url = new URL(`${CF_API}/accounts/${ACCOUNT}/r2/buckets/${BUCKET}/objects`)
    url.searchParams.set('prefix', 'library/')
    url.searchParams.set('per_page', '1000')
    if (cursor) url.searchParams.set('cursor', cursor)
    const response = await fetch(url, { headers: { authorization: `Bearer ${TOKEN}` } })
    if (!response.ok) {
      fail(`listing failed: ${response.status} ${(await response.text().catch(() => '')).slice(0, 200)}`)
    }
    const body = await response.json().catch(() => null)
    const rows = body?.result ?? body?.objects ?? []
    for (const row of rows) {
      const key = row.key ?? row.name
      if (key) keys.set(key, { size: row.size ?? null, uploaded: row.uploaded ?? row.last_modified ?? null })
    }
    pages += 1
    const next = body?.result_info?.cursor ?? body?.cursor ?? null
    if (!next || rows.length === 0) break
    cursor = next
  }
  return { keys, pages }
}

/** One CSV record per line, quotes handled: a section name may carry a comma. */
function parseCsvLine(line) {
  const out = []
  let field = ''
  let quoted = false
  for (let i = 0; i < line.length; i += 1) {
    const ch = line[i]
    if (quoted) {
      if (ch === '"' && line[i + 1] === '"') {
        field += '"'
        i += 1
      } else if (ch === '"') {
        quoted = false
      } else {
        field += ch
      }
    } else if (ch === '"') {
      quoted = true
    } else if (ch === ',') {
      out.push(field)
      field = ''
    } else {
      field += ch
    }
  }
  out.push(field)
  return out
}

function readKeys(path) {
  const text = fs.readFileSync(path, 'utf8').replace(/^\uFEFF/, '').trim()
  const lines = text.split(/\r?\n/)
  const header = parseCsvLine(lines.shift() ?? '')
  const rows = lines.filter(Boolean).map((line) => {
    const parts = parseCsvLine(line)
    return {
      id: (parts[0] ?? '').trim(),
      code: parts[1] ?? '',
      key: (parts[2] ?? '').trim(),
      sectionCode: parts[3] ?? '',
      sectionEn: parts[4] ?? '',
      sectionAr: parts[5] ?? '',
      active: parts[6] === 't' || parts[6] === 'true',
      month: (parts[7] ?? '').slice(0, 7),
    }
  })
  return { header, rows }
}

const group = (list, by) => {
  const counts = new Map()
  for (const row of list) counts.set(by(row), (counts.get(by(row)) ?? 0) + 1)
  return [...counts.entries()].sort((a, b) => b[1] - a[1] || String(a[0]).localeCompare(String(b[0])))
}

const shelfOf = (row) =>
  row.sectionCode === '' && row.sectionEn === ''
    ? 'no shelf'
    : `${row.sectionCode} (${row.sectionEn || row.sectionAr})`

const { keys: objects, pages } = await listLibraryObjects()
const { rows } = readKeys(csvPath)

// A reconciliation that read nothing has not reconciled anything. An empty CSV
// is a wrong project, a renamed column or a filter added later - never a library
// with no products - and it would otherwise print zero missing and exit 0.
if (rows.length === 0) fail(`the key file ${csvPath} held no product rows: nothing was reconciled`)

const withKey = rows.filter((row) => row.key !== '')
const withoutKey = rows.filter((row) => row.key === '')

const missing = withKey.filter((row) => !objects.has(row.key))
const missingKeys = new Set(missing.map((row) => row.key))
const referenced = new Set(withKey.map((row) => row.key))
const extra = [...objects.keys()].filter((key) => !referenced.has(key))
const byKey = group(withKey, (row) => row.key)
const shared = byKey.filter(([, n]) => n > 1)
const sharedProducts = shared.reduce((sum, [, n]) => sum + n, 0)

// The one product this was opened for, said by name rather than left in a list.
// Its own row decides which of the four things is true: it may not be in the read
// at all, it may hold no key, its key may have an object behind it, or not.
// The folder as the library actually stores it. It was carried as
// ...9b2516e4f782 for a while - one character out - and every report that said
// "not in this read" was the wrong id being looked for, not a missing picture.
const KNOWN = '5798b789-b47e-4f15-848b-9b2516e4b782'
// The id is the product's own id when the row carries it; the folder is the id
// the import wrote the photo under, which one source photo can share across
// several product codes. The id wins when there is one, because that is the
// product itself; the folder is the fallback for the shared-photo shape.
const knownById = rows.find((row) => row.id === KNOWN)
const knownByFolder = rows.filter((row) => row.key.includes(KNOWN))
const knownRow = knownById ?? knownByFolder[0]
const knownObject = knownRow && knownRow.key !== '' ? objects.get(knownRow.key) : undefined
const knownState =
  knownRow === undefined
    ? 'NOT IN THIS READ (no product row with that id, and no key under that folder)'
    : knownRow.key === ''
      ? `NO KEY AT ALL (product ${knownRow.code} holds no photo key)`
      : knownObject
        ? `key present, object present (${knownObject.size ?? '?'} bytes, uploaded ${knownObject.uploaded ?? 'unknown'})`
        : `key present, object MISSING (${knownRow.key})`

console.log(`bucket: ${BUCKET}`)
console.log(`objects under library/: ${objects.size} (${pages} page(s) listed)`)
console.log(`library products: ${rows.length}`)
console.log(`  holding a photo key: ${withKey.length}`)
console.log(`  holding no key at all: ${withoutKey.length}`)
console.log(`MISSING: ${missingKeys.size} distinct keys with nothing behind them, in ${missing.length} product rows`)
console.log(`ORPHAN: ${extra.length} objects no product points at`)
console.log(`products sharing a key with another product: ${sharedProducts} (on ${shared.length} keys)`)
console.log(
  `the known product ${KNOWN}: ${knownState}` +
    (knownRow
      ? ` - matched by ${knownById ? 'its own id' : 'the photo folder'}, ${knownRow.code}, shelf ${shelfOf(knownRow)}` +
        (knownByFolder.length > 0 ? `; ${knownByFolder.length} product row(s) hold a key under that folder` : '')
      : ''),
)

if (missing.length) {
  console.log('\nmissing, by shelf:')
  for (const [shelf, n] of group(missing, shelfOf)) console.log(`  ${String(n).padStart(5)}\t${shelf}`)
  console.log('\nmissing, by month the product was created:')
  for (const [month, n] of group(missing, (row) => row.month)) console.log(`  ${String(n).padStart(5)}\t${month}`)
  console.log('\nmissing, by state:')
  for (const [state, n] of group(missing, (row) => (row.active ? 'active' : 'retired'))) {
    console.log(`  ${String(n).padStart(5)}\t${state}`)
  }
  console.log('\nthe missing keys themselves:')
  for (const row of missing) console.log(`  ${row.code}\t${row.key}\t${shelfOf(row)}`)
}

if (extra.length) {
  // the folder above an object is the product id the import wrote it under
  const folderOf = (key) => key.split('/')[1] ?? key
  const bytes = extra.reduce((sum, key) => sum + (objects.get(key)?.size ?? 0), 0)
  // A replaced photo is older than the live object its own folder still serves.
  // "Live" is the newest object in that folder a product still points at - not
  // the newest object in the folder, which may itself be an orphan. Every orphan
  // lands in exactly one bucket, and the buckets add up to the total.
  const liveNewestInFolder = new Map()
  for (const [key, meta] of objects) {
    if (!referenced.has(key) || !meta.uploaded) continue
    const folder = folderOf(key)
    const seen = liveNewestInFolder.get(folder)
    if (!seen || meta.uploaded > seen) liveNewestInFolder.set(folder, meta.uploaded)
  }
  const buckets = { undated: 0, noLiveObject: 0, olderThanLive: 0, newerOrSame: 0 }
  for (const key of extra) {
    const mine = objects.get(key)?.uploaded ?? null
    if (!mine) {
      buckets.undated += 1
      continue
    }
    const newestLive = liveNewestInFolder.get(folderOf(key)) ?? null
    if (!newestLive) {
      buckets.noLiveObject += 1
      continue
    }
    if (mine < newestLive) buckets.olderThanLive += 1
    else buckets.newerOrSame += 1
  }
  console.log(`\norphan objects: ${extra.length} in ${group(extra, folderOf).length} folders, ${(bytes / 1024 / 1024).toFixed(1)} MB total`)
  console.log(
    `  older than the live object in their folder: ${buckets.olderThanLive}` +
      ` | newer or same: ${buckets.newerOrSame}` +
      ` | folder holds no live object: ${buckets.noLiveObject}` +
      ` | no uploaded date: ${buckets.undated}`,
  )
  const sum = buckets.olderThanLive + buckets.newerOrSame + buckets.noLiveObject + buckets.undated
  if (sum !== extra.length) console.log(`  WARNING: the buckets add up to ${sum}, not ${extra.length}`)
  const folders = group(extra, folderOf)
  console.log('\norphan objects, by product folder (folder, count, bytes):')
  for (const [folder, n] of folders.slice(0, 40)) {
    const size = extra.filter((key) => folderOf(key) === folder).reduce((sum, key) => sum + (objects.get(key)?.size ?? 0), 0)
    console.log(`  ${String(n).padStart(5)}\t${String(size).padStart(8)}\t${folder}`)
  }
  if (folders.length > 40) console.log(`  ... ${folders.length - 40} more folders`)
  console.log('\nthe orphan keys themselves:')
  for (const key of extra) console.log(`  ${key}`)
}

if (shared.length) {
  console.log('\nkeys more than one product points at (product rows on the key):')
  for (const [key, n] of shared) console.log(`  ${String(n).padStart(5)}\t${key}`)
}

// A non-zero exit when a promise has nothing behind it: the run is red, the
// report is still the artifact, and nothing was changed either way.
process.exit(missingKeys.size === 0 && extra.length === 0 ? 0 : 1)
