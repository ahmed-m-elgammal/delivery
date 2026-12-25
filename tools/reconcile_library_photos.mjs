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
const KNOWN = '5798b789-b47e-4f15-848b-9b2516e4f782'
// Found by the key it is stored under, not by the product's own id: the folder
// in the key is the product the import wrote the photo for, and one source photo
// can be written onto several product codes.
const knownRows = rows.filter((row) => row.key.includes(KNOWN))
const knownRow = knownRows[0]
const knownObject = knownRow ? objects.get(knownRow.key) : undefined
const knownState =
  knownRow === undefined
    ? 'NOT IN THIS READ (no product row holds a key with that folder)'
    : knownRow.key === ''
      ? 'NO KEY AT ALL (the product holds no photo key)'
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
  `the known photo folder ${KNOWN}: ${knownState}` +
    (knownRow
      ? ` - ${knownRows.length} product row(s) point at it, ${knownRow.code} among them, shelf ${shelfOf(knownRow)}`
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
  const dated = extra.filter((key) => objects.get(key)?.uploaded)
  // A replaced photo is older than the object its own folder still serves. The
  // comparison is inside one folder, never across the library, and the newest
  // object per folder is computed in one pass so this stays linear.
  const newestInFolder = new Map()
  const countInFolder = new Map()
  for (const [key, meta] of objects) {
    const folder = folderOf(key)
    countInFolder.set(folder, (countInFolder.get(folder) ?? 0) + 1)
    if (!meta.uploaded) continue
    const seen = newestInFolder.get(folder)
    if (!seen || meta.uploaded > seen) newestInFolder.set(folder, meta.uploaded)
  }
  let olderThanSibling = 0
  let noSibling = 0
  let newerOrSame = 0
  for (const key of extra) {
    const folder = folderOf(key)
    if ((countInFolder.get(folder) ?? 0) < 2) {
      noSibling += 1
      continue
    }
    const mine = objects.get(key)?.uploaded ?? null
    const newest = newestInFolder.get(folder) ?? null
    if (!mine || !newest) continue
    if (mine < newest) olderThanSibling += 1
    else newerOrSame += 1
  }
  console.log(`\norphan objects: ${extra.length} in ${group(extra, folderOf).length} folders, ${(bytes / 1024 / 1024).toFixed(1)} MB total`)
  console.log(
    `  older than the object their folder still serves: ${olderThanSibling}` +
      ` | newer: ${newerOrSame} | alone in their folder: ${noSibling} | undated: ${extra.length - dated.length}`,
  )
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
