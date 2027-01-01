// Ali's pharmacy catalogue, as the file the vendor dashboard's menu import reads.
//
// The dashboard takes a spreadsheet, not a script (his constraint, 1 January:
// "just about loadign data not through sql but through dashboards"). Its columns
// are the ones web/src/features/menu-import/domain/importRows.ts lists, and the
// header words it accepts are in HEADER_ALIASES there. This writes exactly those
// words and nothing else, so the import's own preview is what decides whether a
// row is good.
//
// The source is the 12 json files: category, name, price, image. The output is
// name_en,category,price,in_stock - and no picture column, on purpose. A
// picture cell must be a stored photo key in the shop's own folder
// (web/src/features/menu-import/domain/photoRef.ts), which a spreadsheet cannot
// carry; the image file name would make the import refuse every row. The
// pictures are attached to the items after they are approved.
//
// What it does NOT do: translate. The file is English only, so name_ar stays
// out and the Arabic name is empty. 3,919 product names are not machine
// translated behind anyone's back; that is a job with its own review.
//
// Usage:
//   node tools/pharmacy_catalog_to_csv.mjs --catalog /tmp/catalog --out /tmp/pharmacy.csv

import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'

const arg = (name, fallback = null) => {
  const i = process.argv.indexOf(`--${name}`)
  if (i === -1) return fallback
  const next = process.argv[i + 1]
  return next && !next.startsWith('--') ? next : true
}

const CATALOG = resolve(arg('catalog', '/tmp/catalog'))
const OUT = resolve(arg('out', '/tmp/pharmacy.csv'))

/** One field, quoted only when it has to be: the import trims and splits on the delimiter. */
function cell(value) {
  const text = String(value ?? '').trim()
  return /[",\n\r]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text
}

function main() {
  const files = readdirSync(CATALOG).filter((name) => name.endsWith('.json')).sort()
  if (files.length === 0) throw new Error(`no json files in ${CATALOG}`)

  const rows = []
  const perFile = {}
  for (const file of files) {
    const data = JSON.parse(readFileSync(join(CATALOG, file), 'utf8'))
    if (!Array.isArray(data)) throw new Error(`${file} is not a list of rows`)
    perFile[file] = data.length
    for (const row of data) {
      const name = String(row.name ?? '').trim()
      const category = String(row.category ?? '').trim()
      const price = Number(row.price)
      if (!name) throw new Error(`${file}: a row has no name`)
      if (!category) throw new Error(`${file}: ${name} has no category`)
      if (!Number.isFinite(price) || price < 0) throw new Error(`${file}: ${name} has price ${row.price}`)
      // the price column is whole pounds, as Ali's file has it; the dashboard
      // reads it into pricePiasters itself. The image is deliberately not a
      // column: a sheet can only name a photo the shop already stores, and the
      // import refuses a file name rather than queueing a row approval can
      // never accept (1 Jan 2027: 3,918 rows lost that way).
      rows.push([cell(name), cell(category), cell(price), 'yes'])
    }
  }

  // the header words come from the import's own aliases, not from a guess
  const lines = [['name_en', 'category', 'price', 'in_stock'].join(','), ...rows.map((row) => row.join(','))]
  writeFileSync(OUT, `${lines.join('\n')}\n`)
  console.log(`wrote ${rows.length} rows to ${OUT}`)
  for (const [file, n] of Object.entries(perFile)) console.log(`  ${file}: ${n}`)
}

main()
