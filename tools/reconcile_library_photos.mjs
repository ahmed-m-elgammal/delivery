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
//   code,photo_key,section_code,section_en,section_ar,is_active,created_month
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
      if (key) keys.set(key, row.size ?? null)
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
      code: parts[0] ?? '',
      key: (parts[1] ?? '').trim(),
      sectionCode: parts[2] ?? '',
      sectionEn: parts[3] ?? '',
      sectionAr: parts[4] ?? '',
      active: parts[5] === 't' || parts[5] === 'true',
      month: (parts[6] ?? '').slice(0, 7),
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
const withKey = rows.filter((row) => row.key !== '')
const withoutKey = rows.filter((row) => row.key === '')

const missing = withKey.filter((row) => !objects.has(row.key))
const referenced = new Set(withKey.map((row) => row.key))
const extra = [...objects.keys()].filter((key) => !referenced.has(key))
const shared = group(
  withKey.filter((row, index, all) => all.findIndex((other) => other.key === row.key) !== index),
  (row) => row.key,
)

// The one key this was opened for, said by name rather than left in a list.
const KNOWN = '5798b789-b47e-4f15-848b-9b2516e4f782'
const knownMissing = missing.filter((row) => row.key.includes(KNOWN))

console.log(`bucket: ${BUCKET}`)
console.log(`objects under library/: ${objects.size} (${pages} page(s) listed)`)
console.log(`library products: ${rows.length}`)
console.log(`  holding a photo key: ${withKey.length}`)
console.log(`  holding no key at all: ${withoutKey.length}`)
console.log(`MISSING objects (a key with nothing behind it): ${missing.length}`)
console.log(`ORPHAN objects (an object no product points at): ${extra.length}`)
console.log(`keys two or more products share: ${shared.length}`)
console.log(
  knownMissing.length === 0
    ? `the known one (${KNOWN}): present in the bucket`
    : `the known one (${KNOWN}): MISSING - ${knownMissing.map((row) => `${row.code} ${row.sectionEn}`).join(', ')}`,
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
  const folders = group(extra, (key) => key.split('/')[1] ?? key)
  console.log('\norphan objects, by product folder:')
  for (const [folder, n] of folders) console.log(`  ${String(n).padStart(5)}\t${folder}`)
  console.log('\nthe orphan keys themselves:')
  for (const key of extra) console.log(`  ${key}`)
}

if (shared.length) {
  console.log('\nkeys more than one product points at:')
  for (const [key, n] of shared) console.log(`  ${String(n).padStart(5)}\t${key}`)
}

// A non-zero exit when a promise has nothing behind it: the run is red, the
// report is still the artifact, and nothing was changed either way.
process.exit(missing.length === 0 && extra.length === 0 ? 0 : 1)
