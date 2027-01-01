# Attaching the pharmacy's pictures to its items (plan v1)

Status: built on this branch, waiting on review. Written 1 January 2027.

The catalogue load puts 3,919 items on the test shop with no pictures. The
pictures are in the bucket already (3,918 of them, one item has none in Ali's
file). This is the screen that puts each picture on its item, in bulk, from the
dashboard.

## Where it lives, and why not the admin console

An item's picture can only be written by the shop itself. `set_item_photo`
(0195) refuses any caller who is not staff of that item's shop, and there is no
admin policy on `items` and no admin function that writes a photo. An admin door
would mean a new database function, which is a migration, and this job runs with
no new migration anywhere.

So the screen is on the vendor dashboard, at `/menu/photos`, and the pharmacy's
own login runs it. That also matches the rule the product already follows
(0195): a picture is not a price, so it goes live with no approval step.

## The input: a map, not a guess

The bucket key for a photo is `menus/<shop id>/<id>.webp`, and `<id>` is derived
from the row's own image path (the uploader's `idOf`, sha256 of
`photo\0<shop id>\0<image path>`). Nothing in the app can work that out from an
item's name, so the pairing is written down once, by a tool that has both halves:

    node tools/pharmacy_photo_map.mjs --catalog <catalog dir> \
      --vendor-id <the pharmacy's vendors.id> --out pharmacy-photo-map.csv

It writes `name_en,category,photo`, one row per catalogue row that has a
picture, with `photo` holding the full key. The same file is what the screen
takes.

## What the screen matches on

Exact `name_en` plus `category`, after trimming and collapsing runs of spaces.
No fuzzy matching, no sound-alike, no price comparison.

Why that is reliable for this file: in Ali's 3,919 rows the name is unique
across the whole catalogue, and the name-and-category pair is unique too, so a
row can only point at one item. The items in the shop were created from these
same rows by the menu import, so the strings are the ones in the file. If two
items in the shop still normalise to the same name and category, the row is
refused and listed, not guessed at.

## What it does, in order

1. Reads the shop's own items (id, both names, category, current picture key) and
   its categories, through the existing signed-in session. Nothing else is read.
2. Parses the map and checks every key's shape and shop segment. That is all the
   preview can do: whether the object is really in the bucket is asked during the
   run, one row at a time, through the shop's own read route - 200 is there, 404
   is not, anything else stops the run rather than pretending the picture is
   missing.
3. Builds the plan and shows it before writing anything: how many rows will
   attach, how many items already have a picture (skipped), how many rows found
   no item, how many were refused and why.
4. On confirm, writes one item at a time through `set_item_photo`, with a
   progress count and a stop button. A stopped run leaves what it wrote and the
   next run of the same file skips those, because an item already pointing at
   the same key is skipped.
5. Ends with the four counts and the unmatched rows listed on screen.

## What it never does

- Creates an item, a category or a variant.
- Changes a name, a price, a category or the in-stock switch.
- Touches a picture that is already set, unless "replace pictures already set"
  is switched on. Off by default.
- Deletes anything. Taking a picture off an item stays where it is today, on the
  item itself.

## What can go wrong, and what the screen says

| Case | What happens |
| --- | --- |
| Row matches no item | Counted, listed, nothing written for it |
| Two items share the name and category | Refused, listed, nothing written |
| Key not this shop's, or the wrong shape | Refused before any write |
| Key not in the bucket | Planned as attach, then skipped during the run and listed as "picture not in the folder" |
| The bucket cannot be asked (session, throttling, worker error) | The run stops with an error; nothing after it is written |
| Item already has a picture | Skipped unless replace is on. This is a rule of this screen: the server function the screen calls would happily overwrite, because it is the same one the item sheet uses |
| The run stops halfway | Already-written items stay; re-running the same file continues |

## Size

3,918 photos and 3,919 items in this catalogue. That is 3,918 key checks and up
to 3,919 writes, so the screen works through them with a progress count rather
than in one request. The worker's daily upload allowance does not apply: nothing
is uploaded here, only read back and pointed at.
