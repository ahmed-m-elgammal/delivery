// Load Ali's pharmacy catalogue onto the test project: photos to the bucket,
// rows to vendors / categories / items / item_variants.
//
// This is NOT the item library. tools/import_item_library.mjs writes
// library_products and library_sections, the shelf every vendor browses, and its
// photos live under library/<product uuid>/. A pharmacy's own catalogue is a
// vendor with a menu, so its rows are different and its photos live under
// menus/<vendor uuid>/ - the pharmacy's own folder, which no other shop and no
// library browse can reach.
//
// The two facts the whole script hangs on:
//
//   * the only key shapes the bucket's public read route serves are the four in
//     workers/menu-photos/src/config.ts (KEY_PATTERN, BRAND_KEY_PATTERN,
//     THUMB_PATTERN, LIBRARY_KEY_PATTERN). A key outside them uploads fine and
//     then 404s in the app, so the key is built to match KEY_PATTERN exactly:
//     menus/<vendor uuid>/<uuid>.webp.
//
//   * a price lives on item_variants, not on items (0004_catalog.sql). An item
//     with no variant is an item with no price.
//
// Idempotent by construction: every id is derived from the row's own content, so
// a second run updates the same rows instead of duplicating them, and every
// photo already in the bucket is skipped. A stopped run resumes.
//
// Usage:
//   CLOUDFLARE_API_TOKEN=… CLOUDFLARE_ACCOUNT_ID=… SUPABASE_DB_URL='postgres://…' \
//   node tools/import_pharmacy_catalog.mjs --zip catalog.zip --work /tmp/ph \
//     --vendor-slug pharmacy --summary /tmp/pharmacy-summary.json
//
//   add --dry-run to read and count the file and touch neither the bucket nor
//   the database.

import { createHash } from 'node:crypto'
import { execFileSync } from 'node:child_process'
import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'

const arg = (name, fallback = null) => {
  const i = process.argv.indexOf(`--${name}`)
  if (i === -1) return fallback
  const next = process.argv[i + 1]
  return next && !next.startsWith('--') ? next : true
}

const DRY = process.argv.includes('--dry-run')
const ZIP = arg('zip')
const WORK = resolve(arg('work', '/tmp/pharmacy-work'))
const VENDOR_SLUG = arg('vendor-slug', 'pharmacy')
const SUMMARY = resolve(arg('summary', '/tmp/pharmacy-summary.json'))
const BATCH = Number(arg('batch', 500))

// Piasters, not pounds. packages/catalog/lib/src/data/catalog_mapper.dart:163
// maps the API's variant price straight into the app's `pricePiasters` field
// (`pricePiasters: (v['price'] as num).toInt()`), so item_variants.price is in
// piasters and a 143 EGP product is written as 14300. The load prints three
// prices it found in the project before it writes anything, so the run log
// shows the unit it is working in.
const PRICE_UNIT = 100

const BUCKET = process.env.R2_BUCKET || 'marketak-menu-photos'
const CF_API = (process.env.CLOUDFLARE_API_BASE || 'https://api.cloudflare.com/client/v4').replace(/\/+$/, '')
const TARGET = process.env.PHARMACY_LOAD_TARGET || 'test'

// ---------------------------------------------------------------- identity

/** A stable uuid-shaped id from a string: same input, same id, every run. */
function idOf(...parts) {
  const h = createHash('sha256').update(parts.join('\u0000')).digest('hex')
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20, 32)}`
}

// ---------------------------------------------------------------- the file

function readCatalog() {
  const dir = resolve(arg('catalog', join(WORK, 'catalog')))
  const files = readdirSync(dir).filter((f) => f.endsWith('.json')).sort()
  if (files.length === 0) throw new Error(`no json files in ${dir}`)
  const rows = []
  const perFile = {}
  for (const file of files) {
    const data = JSON.parse(readFileSync(join(dir, file), 'utf8'))
    if (!Array.isArray(data)) throw new Error(`${file} is not a list of rows`)
    let kept = 0
    for (const [i, row] of data.entries()) {
      const name = String(row.name ?? '').trim()
      const category = String(row.category ?? '').trim()
      const price = Number(row.price)
      if (!name) throw new Error(`${file} row ${i}: no name`)
      if (!category) throw new Error(`${file} row ${i}: no category`)
      if (!Number.isFinite(price) || price < 0) throw new Error(`${file} row ${i}: bad price ${row.price}`)
      const image = String(row.image ?? '').trim()
      rows.push({ file, category, name, price, image })
      kept += 1
    }
    perFile[file] = kept
  }
  return { rows, perFile }
}

// ---------------------------------------------------------------- the bucket

function cloudflare() {
  const token = (process.env.CLOUDFLARE_API_TOKEN || '').trim()
  const account = (process.env.CLOUDFLARE_ACCOUNT_ID || '').trim()
  if (!token || !account) {
    throw new Error('CLOUDFLARE_API_TOKEN and CLOUDFLARE_ACCOUNT_ID are both needed to upload a photo')
  }
  const base = `${CF_API}/accounts/${account}/r2/buckets/${BUCKET}/objects`
  const auth = { authorization: `Bearer ${token}` }
  return {
    name: 'cloudflare-api',
    async has(key) {
      const res = await fetch(`${base}/${encodeURI(key)}`, { method: 'HEAD', headers: auth })
      if (res.status === 404) return false
      if (res.ok) return true
      throw new Error(`head ${key} answered ${res.status}`)
    },
    async put(key, bytes, contentType) {
      const res = await fetch(`${base}/${encodeURI(key)}`, {
        method: 'PUT',
        headers: { ...auth, 'content-type': contentType },
        body: bytes,
      })
      if (!res.ok) throw new Error(`put ${key} answered ${res.status}: ${(await res.text()).slice(0, 200)}`)
    },
  }
}

// ---------------------------------------------------------------- the database

function psql(sql) {
  const url = process.env.SUPABASE_DB_URL
  if (!url) throw new Error('SUPABASE_DB_URL is not set')
  return execFileSync('psql', [url, '-v', 'ON_ERROR_STOP=1', '-q', '-t', '-A', '-c', sql], {
    encoding: 'utf8',
    maxBuffer: 64 * 1024 * 1024,
  }).trim()
}

const q = (s) => `'${String(s).replace(/'/g, "''")}'`
const jq = (o) => `${q(JSON.stringify(o))}::jsonb`

// ---------------------------------------------------------------- the run

async function main() {
  const startedAt = new Date().toISOString()
  const { rows, perFile } = readCatalog()
  console.log(`read ${rows.length} rows from ${Object.keys(perFile).length} files`)
  for (const [file, n] of Object.entries(perFile)) console.log(`  ${file}: ${n}`)

  const categories = []
  for (const row of rows) if (!categories.includes(row.category)) categories.push(row.category)

  const vendorId = idOf('vendor', VENDOR_SLUG)
  const items = rows.map((row, index) => {
    const itemId = idOf('item', VENDOR_SLUG, row.name)
    const photoId = idOf('photo', VENDOR_SLUG, row.image || row.name)
    return {
      ...row,
      index,
      itemId,
      variantId: idOf('variant', itemId, 'default'),
      categoryId: idOf('category', VENDOR_SLUG, row.category),
      // the key the public read route will serve, and nothing else
      photoKey: row.image ? `menus/${vendorId}/${photoId}.webp` : null,
      photoPath: row.image ? join(WORK, 'catalog', row.image) : null,
    }
  })

  // Held out of the app: --hold-category (every item in that category) and
  // --hold-file (one item name per line). Nothing is held by default: on 1 Jan
  // Ali decided the whole catalogue loads visible, having been told the store
  // risk twice. The mechanism stays so a later run can hold a list without a
  // code change.
  const holdFile = arg('hold-file')
  const holdNames = holdFile ? new Set(readFileSync(holdFile, 'utf8').split('\n').map((s) => s.trim()).filter(Boolean)) : new Set()
  const holdCategories = new Set(
    process.argv.includes('--hold-category')
      ? process.argv.reduce((acc, v, i) => (v === '--hold-category' && process.argv[i + 1] ? [...acc, process.argv[i + 1]] : acc), [])
      : []
  )
  const isHeld = (item) => holdNames.has(item.name) || holdCategories.has(item.category)
  const heldCount = items.filter(isHeld).length

  const withPhoto = items.filter((i) => i.photoKey)
  const missing = items.filter((i) => !i.photoKey).map((i) => i.name)
  console.log(`${items.length} items, ${withPhoto.length} with a photo, ${categories.length} categories`)
  if (missing.length) console.log(`no photo of its own: ${missing.join(', ')}`)

  const summary = {
    target: TARGET,
    started_at: startedAt,
    vendor_id: vendorId,
    vendor_slug: VENDOR_SLUG,
    rows_in_file: rows.length,
    per_file: perFile,
    categories: categories.length,
    items: items.length,
    items_with_photo: withPhoto.length,
    items_without_photo: missing.length,
    photos_uploaded: 0,
    photos_skipped: 0,
    items_written: 0,
    held: heldCount,
  }

  if (DRY) {
    console.log('dry run: nothing uploaded, nothing written')
    writeFileSync(SUMMARY, JSON.stringify(summary, null, 2))
    return summary
  }

  // 1. the vendor and its one branch. Created as a draft and left that way:
  //    nothing a customer can order from until it has been looked at.
  psql(`
    insert into vendor_types (code, name, icon_key, sort_order, is_active)
    values ('pharmacy', '{"ar":"صيدلية","en":"Pharmacy"}', 'pharmacy', 5, true)
    on conflict (code) do update set name = excluded.name, is_active = true;

    insert into vendors (id, type_code, slug, name, description, status)
    values (${q(vendorId)}::uuid, 'pharmacy', ${q(VENDOR_SLUG)},
            '{"en":"Pharmacy"}'::jsonb, null, 'draft')
    on conflict (id) do update set name = excluded.name, type_code = excluded.type_code;

    insert into vendor_branches (id, vendor_id, name, address)
    select ${q(idOf('branch', VENDOR_SLUG))}::uuid, ${q(vendorId)}::uuid, 'Main', null
    where not exists (select 1 from vendor_branches where vendor_id = ${q(vendorId)}::uuid);
  `)

  // 2. the categories, in the file's own order
  for (const [i, name] of categories.entries()) {
    psql(`
      insert into categories (id, vendor_id, name, sort_order, is_active)
      values (${q(idOf('category', VENDOR_SLUG, name))}::uuid, ${q(vendorId)}::uuid,
              ${jq({ en: name })}, ${i}, true)
      on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order;
    `)
  }
  console.log(`wrote ${categories.length} categories`)

  // 3. the photos, skipping anything already in the bucket so a re-run resumes
  //
  //    Before a single row is written, show the unit the project is already in:
  //    three live prices from another shop. A cappuccino at 3500 is piasters and
  //    this constant is right; three-digit numbers would mean the opposite.
  if (!DRY) {
    try {
      const sample = psql(`
        select string_agg(i.name->>'en' || ' = ' || v.price, ' | ')
        from (select id, name from items where deleted_at is null limit 3) i
        join item_variants v on v.item_id = i.id`)
      console.log(`prices already in the project: ${sample || '(none)'}`)
    } catch (error) {
      console.log(`could not read a sample price: ${error.message}`)
    }
  }

  const door = cloudflare()
  let done = 0
  for (const item of withPhoto) {
    if (!existsSync(item.photoPath)) throw new Error(`photo missing from the zip: ${item.photoPath}`)
    if (await door.has(item.photoKey)) {
      summary.photos_skipped += 1
    } else {
      await door.put(item.photoKey, readFileSync(item.photoPath), 'image/webp')
      summary.photos_uploaded += 1
      // Cloudflare's API window is 1,200 per five minutes; 250ms is 1,200 a
      // five-minute window with room to spare.
      await new Promise((r) => setTimeout(r, 250))
    }
    done += 1
    if (done % 250 === 0) console.log(`photos ${done}/${withPhoto.length}`)
  }
  console.log(`photos: ${summary.photos_uploaded} uploaded, ${summary.photos_skipped} already there`)

  // 4. the items, in batches. The price goes on the variant; the item carries
  //    the name, the category and the photo key.
  for (let start = 0; start < items.length; start += BATCH) {
    const batch = items.slice(start, start + BATCH)
    const payload = batch.map((item) => ({
      id: item.itemId,
      vendor_id: vendorId,
      category_id: item.categoryId,
      name: { en: item.name },
      image_key: item.photoKey,
      is_available: true,
      needs_preparation: false,
      sort_order: item.index,
      attributes: isHeld(item) ? { rx_only: true } : {},
      deleted_at: isHeld(item) ? new Date().toISOString() : null,
      variant_id: item.variantId,
      price: Math.round(item.price * PRICE_UNIT),
    }))

    psql(`
      with rows as (
        select * from jsonb_to_recordset(${jq(payload)}::jsonb) as x(
          id uuid, vendor_id uuid, category_id uuid, name jsonb, image_key text,
          is_available boolean, needs_preparation boolean, sort_order int,
          attributes jsonb, deleted_at timestamptz, variant_id uuid, price bigint
        )
      ),
      upserted as (
        insert into items (id, vendor_id, category_id, name, image_key, is_available,
                           needs_preparation, sort_order, attributes, deleted_at)
        select id, vendor_id, category_id, name, image_key, is_available,
               needs_preparation, sort_order, attributes, deleted_at from rows
        on conflict (id) do update set
          category_id = excluded.category_id, name = excluded.name,
          image_key = excluded.image_key, is_available = excluded.is_available,
          sort_order = excluded.sort_order, attributes = excluded.attributes,
          deleted_at = excluded.deleted_at, updated_at = now()
        returning id
      )
      insert into item_variants (id, item_id, label, price, is_available, sort_order)
      select variant_id, id, '{"en":"Default"}'::jsonb, price, true, 0 from rows
      on conflict (id) do update set price = excluded.price, label = excluded.label;
    `)
    summary.items_written += batch.length
    console.log(`items ${summary.items_written}/${items.length}`)
  }

  // 5. read the counts back, out of the database, and fail unless they match
  const held0 = heldCount
  summary.held = held0
  const counts = JSON.parse(
    psql(`
      select json_build_object(
        'categories', (select count(*) from categories where vendor_id = ${q(vendorId)}::uuid and is_active),
        'items', (select count(*) from items where vendor_id = ${q(vendorId)}::uuid and deleted_at is null),
        'held', (select count(*) from items where vendor_id = ${q(vendorId)}::uuid and deleted_at is not null),
        'with_photo', (select count(*) from items where vendor_id = ${q(vendorId)}::uuid and deleted_at is null and image_key is not null),
        'with_price', (select count(*) from items i join item_variants v on v.item_id = i.id
                        where i.vendor_id = ${q(vendorId)}::uuid and i.deleted_at is null)
      )`)
  )
  summary.counts = counts
  console.log(`the project holds: ${JSON.stringify(counts)}`)

  const problems = []
  if (counts.items !== items.length - held0) problems.push(`items ${counts.items} != ${items.length - held0}`)
  if (counts.categories !== categories.length) problems.push(`categories ${counts.categories} != ${categories.length}`)
  if (counts.with_photo !== withPhoto.length - held0) problems.push(`photos ${counts.with_photo}`)
  if (counts.with_price !== counts.items) problems.push(`items with a price ${counts.with_price} != ${counts.items}`)
  summary.ok = problems.length === 0
  summary.problems = problems
  summary.finished_at = new Date().toISOString()
  writeFileSync(SUMMARY, JSON.stringify(summary, null, 2))
  if (problems.length) throw new Error(`the load did not land: ${problems.join('; ')}`)
  return summary
}

main().then(
  (s) => {
    console.log('done')
    console.log(JSON.stringify(s, null, 2))
  },
  (error) => {
    console.error(error.message)
    process.exit(1)
  }
)
