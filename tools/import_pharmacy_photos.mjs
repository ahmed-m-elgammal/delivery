// Put Ali's pharmacy photos in the bucket, under the pharmacy's own folder.
//
// Photos only. This script writes no database row and creates no item: the
// catalogue's rows arrive through the vendor dashboard's menu import and the
// admin approval queue (Ali, 1 January: "just about loadign data not through sql
// but through dashboards"), and this is the one part a dashboard cannot do at
// this size - the item photo picker takes one picture at a time and the
// allowance is 60 a day.
//
// The key is the thing that has to be right. The bucket's public read route
// serves exactly four key shapes (workers/menu-photos/src/config.ts), so a key
// outside them uploads fine and then 404s in the app. This builds
// menus/<vendor uuid>/<uuid>.webp, which is KEY_PATTERN: the pharmacy's own
// folder, keyed by its own vendor id, and not the shared library prefix.
//
// Idempotent: the object key is derived from the row's own image path, so a
// second run skips what is already there and a stopped run resumes.
//
// Usage:
//   CLOUDFLARE_API_TOKEN=… CLOUDFLARE_ACCOUNT_ID=… \
//   node tools/import_pharmacy_photos.mjs --catalog /tmp/pharmacy-work/catalog \
//     --vendor-id <the pharmacy's vendors.id> --summary /tmp/pharmacy-photos.json
//
//   add --dry-run to count what it would upload and touch nothing.

import { createHash } from 'node:crypto'
import { existsSync, readFileSync, readdirSync, realpathSync, writeFileSync } from 'node:fs'
import { join, resolve, sep } from 'node:path'

const arg = (name, fallback = null) => {
  const i = process.argv.indexOf(`--${name}`)
  if (i === -1) return fallback
  const next = process.argv[i + 1]
  return next && !next.startsWith('--') ? next : true
}

const DRY = process.argv.includes('--dry-run')
const CATALOG = resolve(arg('catalog', '/tmp/pharmacy-work/catalog'))
const VENDOR_ID = String(arg('vendor-id', '') || '').trim()
const SUMMARY = resolve(arg('summary', '/tmp/pharmacy-photos.json'))
const BUCKET = process.env.R2_BUCKET || 'marketak-menu-photos'
const CF_API = (process.env.CLOUDFLARE_API_BASE || 'https://api.cloudflare.com/client/v4').replace(/\/+$/, '')

const VENDOR = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/

/** A stable uuid-shaped id from a string: same input, same key, every run. */
function idOf(...parts) {
  const h = createHash('sha256').update(parts.join('\u0000')).digest('hex')
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20, 32)}`
}

/**
 * What the bytes actually are, not what the file is called. A webp starts with
 * RIFF....WEBP; anything else is uploaded as bytes rather than served to a phone
 * as a picture it cannot decode.
 */
function typeOf(bytes) {
  const riff = bytes.subarray(0, 4).toString('ascii') === 'RIFF'
  const webp = bytes.subarray(8, 12).toString('ascii') === 'WEBP'
  return riff && webp ? 'image/webp' : 'application/octet-stream'
}

function cloudflare() {
  const token = (process.env.CLOUDFLARE_API_TOKEN || '').trim()
  const account = (process.env.CLOUDFLARE_ACCOUNT_ID || '').trim()
  if (!token || !account) {
    throw new Error('CLOUDFLARE_API_TOKEN and CLOUDFLARE_ACCOUNT_ID are both needed to upload a photo')
  }
  const base = `${CF_API}/accounts/${account}/r2/buckets/${BUCKET}/objects`
  const auth = { authorization: `Bearer ${token}` }
  return {
    async has(key) {
      // A HEAD is answered 405 by this API, so ask for the first byte instead:
      // the same refusal that made 914 switch the photo worker to a ranged GET.
      // 200 or 206 means the object is there, 404 means it is not.
      const res = await fetch(`${base}/${encodeURI(key)}`, {
        method: 'GET',
        headers: { ...auth, range: 'bytes=0-0' },
      })
      // drain the byte: an unpaced re-run asks about every photo back to back,
      // and an undrained body on each of those is what stalls connections
      // instead of failing cleanly. A body without cancel is nothing to drain.
      try {
        await res.body?.cancel?.()
      } catch {}
      if (res.status === 404) return false
      if (res.ok || res.status === 206) return true
      throw new Error(`read ${key} answered ${res.status}`)
    },
    async put(key, bytes) {
      const res = await fetch(`${base}/${encodeURI(key)}`, {
        method: 'PUT',
        headers: { ...auth, 'content-type': typeOf(bytes) },
        body: bytes,
      })
      if (!res.ok) throw new Error(`put ${key} answered ${res.status}: ${(await res.text()).slice(0, 200)}`)
    },
  }
}

function readCatalog() {
  const files = readdirSync(CATALOG).filter((name) => name.endsWith('.json')).sort()
  if (files.length === 0) throw new Error(`no json files in ${CATALOG}`)
  const photos = []
  const perFile = {}
  for (const file of files) {
    const data = JSON.parse(readFileSync(join(CATALOG, file), 'utf8'))
    if (!Array.isArray(data)) throw new Error(`${file} is not a list of rows`)
    perFile[file] = data.length
    for (const row of data) {
      const image = String(row.image ?? '').trim()
      if (!image) continue
      // the row's own path, resolved and fenced: a name with ../ in it must not
      // read a file from outside the catalog and upload it
      const full = resolve(CATALOG, image)
      if (full !== CATALOG && !full.startsWith(CATALOG + sep)) {
        throw new Error(`a row in ${file} points outside the catalog: ${image}`)
      }
      photos.push({
        file,
        image,
        path: full,
        // the only key shape the public read route serves that is not the library
        key: `menus/${VENDOR_ID}/${idOf('photo', VENDOR_ID, image)}.webp`,
      })
    }
  }
  return { photos, perFile }
}

async function main() {
  if (!VENDOR.test(VENDOR_ID)) {
    throw new Error('--vendor-id must be the pharmacy\'s own uuid: the key shape the app serves carries it')
  }
  const { photos, perFile } = readCatalog()
  console.log(`read ${photos.length} photos from ${Object.keys(perFile).length} files`)
  const summary = {
    vendor_id: VENDOR_ID,
    bucket: BUCKET,
    rows_in_file: Object.values(perFile).reduce((a, b) => a + b, 0),
    photos: photos.length,
    per_file: perFile,
    uploaded: 0,
    already_there: 0,
    started_at: new Date().toISOString(),
  }

  if (DRY) {
    console.log(`dry run: would upload ${photos.length} to ${photos[0]?.key.replace(/\/[^/]+$/, '/…') ?? ''}`)
    writeFileSync(SUMMARY, JSON.stringify(summary, null, 2))
    return summary
  }

  // the fence is checked again on the real path: a zip can carry a symlink that
  // points outside the catalog, which resolve alone would follow
  const ROOT_REAL = realpathSync(CATALOG)
  const door = cloudflare()
  let done = 0
  for (const photo of photos) {
    if (!existsSync(photo.path)) throw new Error(`photo missing from the zip: ${photo.path}`)
    const real = realpathSync(photo.path)
    if (real !== ROOT_REAL && !real.startsWith(ROOT_REAL + sep)) {
      throw new Error(`a photo resolves outside the catalog: ${photo.image}`)
    }
    if (await door.has(photo.key)) {
      summary.already_there += 1
    } else {
      await door.put(photo.key, readFileSync(photo.path))
      summary.uploaded += 1
      // Cloudflare's API window is 1,200 per five minutes; 250ms is that with
      // room to spare, so a run does not spend its time answering 429
      await new Promise((r) => setTimeout(r, 250))
    }
    done += 1
    if (done % 250 === 0) console.log(`photos ${done}/${photos.length}`)
  }
  summary.finished_at = new Date().toISOString()
  writeFileSync(SUMMARY, JSON.stringify(summary, null, 2))
  console.log(`uploaded ${summary.uploaded}, already there ${summary.already_there}`)
  return summary
}

main().then(
  (summary) => console.log(JSON.stringify({ photos: summary.photos, uploaded: summary.uploaded }, null, 2)),
  (error) => {
    console.error(error.message)
    process.exit(1)
  }
)
