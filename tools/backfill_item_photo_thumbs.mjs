// Fill in the 256 px thumbnail for every item photo that does not have one.
//
// A photo uploaded before thumbnails existed has only the 1200 px original, and
// every slot in both apps is 84 logical pixels or less: those photos still cost
// about thirteen times the bytes the screen uses. This walks the photos the
// vendor's own items point at, makes a 256 px JPEG of each, and stores it beside
// the photo with POST /photos/thumb.
//
// It is idempotent: a photo whose thumbnail is already there answers with the
// thumbnail's own bytes, so a run that dies half way is finished by running it
// again.
//
//   GATEWAY_URL=https://<worker> SUPABASE_URL=https://<project>.supabase.co \
//   SUPABASE_PUBLISHABLE_KEY=sb_publishable_... VENDOR_TOKEN=<access token> \
//   node tools/backfill_item_photo_thumbs.mjs
//
// The token decides the scope: the query runs on it, so row level security
// returns exactly the items that login may act for, and the gateway refuses a key
// that is not that login's own. Run it once per store.
//
// The resize is ImageMagick's, because Node has no image codec and neither has
// the worker: the dashboard draws its thumbnails in a canvas, and this is the
// command-line equivalent of the same operation. `magick` is used when the
// machine has ImageMagick 7, `convert` otherwise. Without either, the tool stops
// before it touches anything and says so.
import { execFile } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { promisify } from 'node:util';

const run = promisify(execFile);

const need = (name) => {
  const value = (process.env[name] ?? '').trim();
  if (value === '') {
    console.error(`missing ${name}`);
    process.exit(2);
  }
  return value;
};

const GATEWAY = need('GATEWAY_URL').replace(/\/+$/, '');
const SUPABASE = need('SUPABASE_URL').replace(/\/+$/, '');
const ANON = need('SUPABASE_PUBLISHABLE_KEY');
const TOKEN = need('VENDOR_TOKEN');
const THUMB_SIDE = Number((process.env.THUMB_SIDE ?? '256').trim());

/** `magick` on ImageMagick 7, `convert` on 6. Null when neither is installed. */
async function resizer() {
  for (const [command, prefix] of [['magick', []], ['convert', []]]) {
    try {
      await run(command, ['-version']);
      return { command, prefix };
    } catch {
      // try the next one
    }
  }
  return null;
}

/** 256 px on the long side at quality 80, the same rule the dashboard's canvas uses. */
async function resizeJpeg(tool, bytes, side) {
  const dir = await mkdtemp(join(tmpdir(), 'item-thumb-'));
  try {
    const from = join(dir, 'in');
    const to = join(dir, 'out.jpg');
    await writeFile(from, bytes);
    await run(tool.command, [...tool.prefix, from, '-auto-orient', '-resize', `${side}x${side}>`, '-quality', '80', '-strip', to]);
    const thumb = await readFile(to);
    return thumb.length > 0 ? thumb : null;
  } catch {
    return null;
  } finally {
    await rm(dir, { recursive: true, force: true });
  }
}

const tool = await resizer();
if (!tool) {
  console.error('ImageMagick is not installed (neither `magick` nor `convert`), and this needs it to resize.');
  console.error('Install it, or run the backfill from the dashboard in a browser, which resizes on a canvas.');
  process.exit(2);
}

const auth = { authorization: `Bearer ${TOKEN}`, apikey: ANON };
const sha = (bytes) => createHash('sha256').update(bytes).digest('hex').slice(0, 12);

const items = await fetch(`${SUPABASE}/rest/v1/items?select=id,image_key&image_key=not.is.null&limit=1000`, {
  headers: auth,
}).then((response) => {
  if (!response.ok) {
    console.error(`the vendor token was not accepted by Supabase (${response.status})`);
    process.exit(1);
  }
  return response.json();
});

const keys = [...new Set(items.map((row) => row.image_key).filter(Boolean))];
console.log(`${items.length} items with a photo, ${keys.length} distinct photos`);

const path = (key) => key.replace(/^menus\//, '');
const photoUrl = (key) => `${GATEWAY}/menu/${path(key)}`;
const thumbUrl = (key) => `${GATEWAY}/menu/${path(key).replace(/\.[a-z]+$/i, '.thumb.jpg')}`;

let made = 0;
let skipped = 0;
let failed = 0;
let thumbBytes = 0;

for (const key of keys) {
  // a thumbnail that is really there comes back as a small picture; the route's
  // fallback for a missing one comes back as the whole photo and says so
  const already = await fetch(thumbUrl(key));
  const marked = already.headers.get('x-photo-thumb') === 'missing';
  if (already.ok && !marked) {
    skipped += 1;
    continue;
  }
  const original = await fetch(photoUrl(key));
  if (!original.ok) {
    console.error(`  ${key}: the photo answered ${original.status}, nothing to shrink`);
    failed += 1;
    continue;
  }
  const bytes = Buffer.from(await original.arrayBuffer());
  const thumb = await resizeJpeg(tool, bytes, THUMB_SIDE);
  if (!thumb) {
    console.error(`  ${key}: ${tool.command} could not read this picture`);
    failed += 1;
    continue;
  }
  const response = await fetch(`${GATEWAY}/photos/thumb?key=${encodeURIComponent(key)}`, {
    method: 'POST',
    headers: { authorization: `Bearer ${TOKEN}`, 'content-type': 'image/jpeg' },
    body: thumb,
  });
  if (!response.ok) {
    console.error(`  ${key}: the thumbnail was refused ${response.status} ${await response.text()}`);
    failed += 1;
    continue;
  }
  made += 1;
  thumbBytes += thumb.length;
  console.log(`  ${key}: ${bytes.length} -> ${thumb.length} bytes (sha ${sha(thumb)})`);
}

console.log(`\n${made} thumbnails written, ${skipped} already there, ${failed} could not be done`);
if (made > 0) console.log(`${(thumbBytes / 1024).toFixed(0)} KB of thumbnails, against the originals they replace`);
if (failed > 0) process.exit(1);
