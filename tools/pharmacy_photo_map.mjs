// The pairing between Ali's catalogue rows and the photos already in the bucket,
// as the file the vendor dashboard's bulk photo attach reads.
//
// The bucket key for a photo is menus/<shop id>/<id>.webp and <id> is derived
// from the row's own image path, the same way tools/import_pharmacy_photos.mjs
// derives it when it uploads. Nothing in the app can work that out from an
// item's name, so the pairing is written down once, here, by the tool that has
// both halves: the catalogue and the shop id.
//
// Output: name_en,category,photo. The photo cell is the full key, so the screen
// can check it belongs to the shop it is attaching into instead of building one.
//
// Usage:
//   node tools/pharmacy_photo_map.mjs --catalog /tmp/pharmacy-work/catalog \
//     --vendor-id <the pharmacy's vendors.id> --out pharmacy-photo-map.csv

import { createHash } from 'node:crypto'
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'

const arg = (name, fallback = null) => {
  const i = process.argv.indexOf(`--${name}`)
  if (i === -1) return fallback
  const next = process.argv[i + 1]
  return next && !next.startsWith('--') ? next : true
}

const CATALOG = resolve(arg('catalog', '/tmp/pharmacy-work/catalog'))
const VENDOR_ID = String(arg('vendor-id', '') || '').trim()
const OUT = resolve(arg('out', 'pharmacy-photo-map.csv'))

const VENDOR = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/

/** The uploader's own derivation, character for character: same input, same key. */
function idOf(...parts) {
  const h = createHash('sha256').update(parts.join('\u0000')).digest('hex')
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20, 32)}`
}

function cell(value) {
  const text = String(value ?? '').trim()
  return /[",\n\r]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text
}

function main() {
  if (!VENDOR.test(VENDOR_ID)) throw new Error(`--vendor-id must be the shop's uuid, got "${VENDOR_ID}"`)
  const files = readdirSync(CATALOG).filter((name) => name.endsWith('.json')).sort()
  if (files.length === 0) throw new Error(`no json files in ${CATALOG}`)

  const rows = []
  let withoutPhoto = 0
  for (const file of files) {
    const data = JSON.parse(readFileSync(join(CATALOG, file), 'utf8'))
    if (!Array.isArray(data)) throw new Error(`${file} is not a list of rows`)
    for (const row of data) {
      const name = String(row.name ?? '').trim()
      const category = String(row.category ?? '').trim()
      const image = String(row.image ?? '').trim()
      if (!name) throw new Error(`${file}: a row has no name`)
      if (!category) throw new Error(`${file}: ${name} has no category`)
      if (!image) {
        withoutPhoto += 1
        continue
      }
      rows.push([cell(name), cell(category), cell(`menus/${VENDOR_ID}/${idOf('photo', VENDOR_ID, image)}.webp`)])
    }
  }

  const lines = [['name_en', 'category', 'photo'].join(','), ...rows.map((row) => row.join(','))]
  writeFileSync(OUT, `${lines.join('\n')}\n`)
  console.log(`wrote ${rows.length} rows to ${OUT}`)
  if (withoutPhoto > 0) console.log(`  ${withoutPhoto} catalogue rows have no picture and are not in the map`)
}

main()
