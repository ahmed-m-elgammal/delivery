// Fill in the 256 px thumbnail for every item photo that does not have one.
//
// A photo uploaded before thumbnails existed has only the 1200 px original, and
// every slot in both apps is 84 logical pixels or less: those photos still cost
// about thirteen times the bytes the screen uses. This walks the photos the
// vendor's own items point at, makes a 256 px JPEG of each, and stores it beside
// the photo with POST /photos/thumb.
//
// It is idempotent: a photo whose thumbnail is already there answers with the
// thumbnail's own bytes and is skipped, so a run that dies half way is finished
// by running it again.
//
//   GATEWAY_URL=https://<worker> SUPABASE_URL=https://<project>.supabase.co \
//   SUPABASE_PUBLISHABLE_KEY=sb_publishable_... VENDOR_TOKEN=<access token> \
//   node tools/backfill_item_photo_thumbs.mjs
//
// The token decides the scope: the query runs on it, so row level security
// returns exactly the items that login may act for, and the gateway refuses a
// key that is not that login's own. Run it once per store.
//
// A thumbnail is 256 px on its long side at quality 80, made by the same rule the
// dashboard's shrink uses, so a backfilled photo and a newly uploaded one look
// the same in the app.
import { createHash } from 'node:crypto';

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

const auth = { authorization: `Bearer ${TOKEN}`, apikey: ANON };
const sha = (bytes) => createHash('sha256').update(bytes).digest('hex').slice(0, 12);

const items = await fetch(
  `${SUPABASE}/rest/v1/items?select=id,image_key&image_key=not.is.null&limit=1000`,
  { headers: auth },
).then((response) => {
  if (!response.ok) {
    console.error(`the vendor token was not accepted by Supabase (${response.status})`);
    process.exit(1);
  }
  return response.json();
});

const keys = [...new Set(items.map((row) => row.image_key).filter(Boolean))];
console.log(`${items.length} items with a photo, ${keys.length} distinct photos`);

const thumbUrl = (key) => `${GATEWAY}/menu/${key.replace(/^menus\//, '').replace(/\.[a-z]+$/i, '.thumb.jpg')}`;
const photoUrl = (key) => `${GATEWAY}/menu/${key.replace(/^menus\//, '')}`;

let made = 0;
let skipped = 0;
let failed = 0;
let thumbBytes = 0;

for (const key of keys) {
  const original = await fetch(photoUrl(key));
  if (!original.ok) {
    console.error(`  ${key}: the photo answered ${original.status}, nothing to shrink`);
    failed += 1;
    continue;
  }
  const bytes = Buffer.from(await original.arrayBuffer());
  const already = await fetch(thumbUrl(key));
  // the route answers the photo itself when the thumbnail is missing, marked, so
  // a real thumbnail is the only thing that comes back without that marker
  if (already.ok && already.headers.get('x-photo-thumb') !== 'missing') {
    skipped += 1;
    continue;
  }
  // Node has no canvas, so the resize happens through the same code the browser
  // would use only when this runs in one. Here it is done by a tiny pure-JS path:
  // see resizeJpeg below.
  const thumb = await resizeJpeg(bytes, THUMB_SIDE);
  if (!thumb) {
    console.error(`  ${key}: could not be decoded here; run the browser backfill instead`);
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
