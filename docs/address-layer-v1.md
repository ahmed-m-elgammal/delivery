# The address layer

What the geocoding providers actually permit, what running our own would cost, and what I would do next.

Checked 17 December 2026. Every number and every quoted term below was read from the linked page that day. Where I am estimating rather than reading, the word **estimate** is on the line.

---

## The short answer

1. **Keep the free chain we have already built.** Three free providers behind one Cloudflare Worker, with a hard budget so we cannot cross anyone's limit. It costs nothing, it is written, and at our size it has enormous headroom.
2. **Put the address store behind it, not in front of it.** Every answer we get becomes our own row, with the provider and the date recorded on it. The map then reads our rows, and a provider is only asked about a point we have never seen. This is the part that makes the whole thing cheap, and it is the part that needs care under ODbL.
3. **Do not self-host the geocoder yet.** It is the right destination, not the right first step: same data, same answers, and a standing monthly obligation that a one-city launch does not need. I would switch when any one of three things happens, and I give the triggers below.
4. **Google is not in your map at all.** The audit found zero Google Maps API calls, zero Maps keys, no Places, no Directions, no Static Maps. What is left of Google in this app is sign-in, push notifications and crash reports. Removing those is a much bigger decision than removing a map.

---

## What we learned this afternoon

The old worker had never recorded a successful call to a provider. The deploy that "passed" had answered 404 on every request, which was the route not having propagated yet, so the one thing the whole free plan rests on was still a guess: is Cloudflare's own network allowed to ask a map provider a question?

It is. This is the probe, run from inside a preview deploy on the pull request, against one point in central Arish, recorded verbatim:

```
"probes": {
  "nominatim": { "kind": "ok",
                 "place": { "road": "Al Saha Street", "houseNumber": null,
                            "area": null, "city": "El Arish" } },
  "geoapify":  { "configured": false },
  "photon":    { "kind": "error" }
}
```

Read that as three separate things, and note that two of them are gaps rather than answers:

- **Nominatim answers a Worker.** A street name, in English, from Cloudflare's network. The premise holds and the free chain is real.
- **Photon did not answer.** The probe records the verdict and not the status code, so this document cannot tell you whether Photon refused us or timed out. That is a gap in the probe, not a finding about Photon.
- **Geoapify was not configured.** There is no key yet, so it was never asked.

So only one of the three is proven, and this document should not read as if it were three. Both gaps close the same way: the probe should record the status code it got, and Geoapify needs a free key, which takes a signup and no card. Neither is done, because nothing is being built until this document has been read.

The preview worker is at `marketak-geocode-preview.ahmedmelgammal6.workers.dev`. Nothing was deployed to production.

---

## What each provider actually permits

There are three different things you can do with an answer, and providers treat them very differently:

- **display it** - show the street name once, to the person who asked
- **cache it** - keep it briefly so you do not ask twice
- **store it** - keep it as your own data and serve it to everyone, forever

Most people assume the three are the same permission. They are not, and the difference decides whether the address store is allowed.

### OpenStreetMap data: the licence, quoted

Nominatim, Geoapify and Photon all serve OpenStreetMap data, which is under the Open Database Licence (ODbL). The OSM Foundation's own summary says you may "copy, distribute, transmit and adapt our data, as long as you credit OpenStreetMap and its contributors", and "if you alter or build upon our data, you may distribute the result only under the same license" ([openstreetmap.org/copyright](https://www.openstreetmap.org/copyright)).

The clause that matters for an address store is the definition of a Derivative Database, because that is what a store of extracted addresses is:

> "Derivative Database" - Means a database based upon the Database, and includes any translation, adaptation, arrangement, modification, or any other alteration of the Database or of a Substantial part of the Contents. This includes, but is not limited to, Extracting or Re-utilising the whole or a Substantial part of the Contents in a new Database.

And the obligation that follows:

> 4.4 Share alike. (a) Any Derivative Database that You Publicly Use must be only under the terms of: [this licence, or a licence declared compatible with it]

Plus the access rule, which is the one people forget:

> 4.6 Access to Derivative Databases. If You Publicly Use a Derivative Database or a Produced Work from a Derivative Database, You must also offer to recipients ... a copy in a machine readable form of: (a) The entire Derivative Database; or (b) A file containing all of the alterations made to the Database or the method of making the alterations...

Two clauses work in our favour. A "Produced Work" - a work such as an image or text resulting from a query - does not create a Derivative Database (4.5 b), and "use of a Derivative Database internally within an organisation is not to the public and therefore does not fall under the requirements of Section 4.4" (4.5 c).

So the honest reading for us:

- A short-lived cache of individual answers is closer to a Produced Work than to a database. It is what every geocoding client does and what Nominatim's policy asks us to do.
- A permanent, searchable address database that our app serves to customers is a Derivative Database. If we build it, we owe attribution, we owe share-alike on that database, and we owe anyone who asks a machine-readable copy of it (or of our alterations).
- That is not a reason to avoid it. It is a reason to design for it from the first row: keep the store clean enough that publishing it is a one-line export rather than a project.

### Nominatim's own policy

The public Nominatim server is donation-funded and its policy is short ([operations.osmfoundation.org/policies/nominatim](https://operations.osmfoundation.org/policies/nominatim/)):

> "No heavy uses (an absolute maximum of 1 request per second)."

> "Apps must make sure that they can switch the service at our request at any time (in particular, switching should be possible without requiring a software update)."

> "If at all possible, set up a proxy and also enable caching of requests."

> "Data is provided under the ODbL license which requires to share alike (although small extractions are likely to be covered by fair usage / fair dealing)."

That last line is the most useful sentence in this document. It is the provider itself saying that a small extraction is probably fine under fair usage. A town's streets are a small extraction. Egypt is not obviously small, which is exactly why the store needs a provenance column and a size we can reason about.

### Geoapify

I read the Terms and Conditions in full (Version 5, dated 2 February 2024, [geoapify.com/terms-and-conditions](https://www.geoapify.com/terms-and-conditions/)). There is **no clause about storing or caching results**. The restrictions are about load, about disguising usage to fit a cheaper plan, and about attribution:

> "When using the Services, you must always provide OpenStreetMap attribution."

> "Geoapify attribution is mandatory when using Free subscription plan."

And the licence granted is narrow in the ordinary way: "Geoapify grants you a non-exclusive, non-transferable, non-sublicensable license to use and access our services."

So Geoapify may be part of the store, with two credit lines rather than one. That is the answer to the question we were told not to assume.

### Photon

Komoot's public Photon instance says only:

> "You can use the API for your project, but please be fair - extensive usage will be throttled. We do not guarantee for the availability and usage might be subject of change in the future." ([photon.komoot.io](https://photon.komoot.io/))

No quota, no storage clause, no promise. It is a courtesy server. It can be a fallback; it should not be a column in the store, because we cannot say what its terms will be next year.

### The contrast: Google and Mapbox are display-only

This is why the same design cannot be pointed at a paid provider without changing shape.

Google's Maps Platform Terms say plainly:

> "(b) No Caching. Customer will not cache Google Maps Content except as expressly permitted under the Maps Service Specific Terms." ([cloud.google.com/maps-platform/terms](https://cloud.google.com/maps-platform/terms))

Mapbox's pricing page is equally direct: its temporary geocoding results "cannot be stored or cached", and permanent geocoding, which may be stored, has no free tier ([mapbox.com/pricing](https://www.mapbox.com/pricing)).

OpenCage is the opposite and worth noting as the exception: every plan including the free trial lists "store data permanently" ([opencagedata.com/pricing](https://opencagedata.com/pricing)). Its free tier is marked "testing only" though, so it is not a production option.

**The rule that falls out of all of this:** a provider that forbids caching cannot be the first provider in a cache-first design. That is why Google and Mapbox are display-only fallbacks in our plan, and why the store is built from OSM-derived answers only.

---

## How this is normally done

Four things, in the order they matter.

**1. Cache first, ask second.** The cache is not an optimisation, it is the design. A town has a few hundred streets; a hundred customers on one street should cost one lookup. Every geocoding client that survives at low cost works this way, and Nominatim's policy asks for it explicitly.

**2. The key is the hard part, and it is not the text.** Our cache key is a coordinate rounded to about 10 metres, plus the language. That has one consequence worth stating clearly, because it was the open question: **Arabic spelling never enters the key.** With and without the alef, with and without tashkeel, typed or pasted, two customers standing in the same spot produce the same key and the same row. There is no normalisation problem in the reverse path.

The problem appears the moment we add search, which is what Ali asked for: a customer typing a street into a box. Then the same street arrives as text, and text has variants:

- alef forms: ا / أ / إ / آ all become one letter
- tashkeel and the superscript alef are dropped entirely
- alef maqsura ى and yeh ي folded together
- teh marbuta ة and heh ه folded together
- tatweel (the stretching character) removed
- Arabic-Indic digits ٠-٩ and ۰-۹ mapped to 0-9
- whitespace collapsed, punctuation stripped

Those rules have to exist **once**, in one function, used by both the Worker and the database. If they exist twice they will disagree, and a disagreement is a duplicate row, and a duplicate row is a duplicate pin on the map - which is exactly what Ali is worried about.

**3. Provenance on every row.** Two columns do most of the work: which provider answered, and when. They buy three things:

- when a provider's terms change, we know which rows came from it without re-geocoding anything
- when a street name changes upstream, we know which rows are stale and can refresh just those
- when someone asks what our address data is built from, the answer is a query rather than an archaeology project

I would add a third: the exact query we made, because "why does this pin say that" is a question that will be asked.

**4. What breaks.** Not the code - the assumptions. A provider blocks us and every new address stops resolving; a street is renamed upstream and our copy is quietly wrong for years; a second provider is added and the same point now has two names in two rows. The store survives all three only if the row carries its provenance and the street has one normalised key.

---

## The option worth arguing: run the geocoder for Egypt ourselves

I was asked to argue this seriously rather than dismiss it, so here it is with numbers.

**What it takes.** The whole of Egypt in OpenStreetMap is **171 MB** as a compressed extract, updated daily ([download.geofabrik.de/africa/egypt.html](https://download.geofabrik.de/africa/egypt.html), read 17 Dec 2026). That is not a big file. Nominatim's own import documentation gives the scale: a full planet needs "at least 64GB of RAM and around 900GB of SSD hard disks" and takes "around 2 days" to import, and for the import step osm2pgsql's cache should be set "approximately to the size of the OSM pbf file" ([nominatim.org/release-docs/latest/admin/Import](https://nominatim.org/release-docs/latest/admin/Import/)).

From those two numbers, a country extract lands a long way below a planet. **Estimate:** a machine with 4 GB of RAM is a working floor for Egypt and 8 GB is comfortable, with 100-200 GB of disk, and the import is an afternoon rather than two days.

**What it costs.** Hetzner's cloud page today lists Regular Performance plans "starting from €5.49 per month, excl. VAT", with dedicated-CPU plans from €36.99 ([hetzner.com/cloud](https://www.hetzner.com/cloud/)). **Estimate:** a machine with the 8 GB this wants, plus a backup volume, is €15-30 a month. Add one day of setup, and a monthly import that has to be watched the first few times.

**What it removes.** All three of the risks at once: there is no free-tier ceiling, no third party whose terms can change under us, and no provider that can block our IP on a Tuesday. The store stops being a derivative of somebody else's service and becomes a copy of the map itself, which we already host tiles from.

**What it does not remove.** The data. It is the same OpenStreetMap data Nominatim serves, so the streets that are unnamed in Arish stay unnamed. Self-hosting buys capacity, independence and a predictable bill; it does not buy a single extra street name. Anyone who expects better addresses from it will be disappointed.

It also adds a new thing to own: a server to patch, a database to back up, an import that fails at 2am, and a Nominatim upgrade every year or so. Right now nobody owns that.

**So when does it win?** Three triggers, any one of which flips it:

1. a provider blocks us for more than a day, or the free chain starts refusing addresses in a way customers notice
2. our monthly provider calls pass roughly 60% of the caps, which is about 3,000 calls a day
3. the store outgrows a town: **100,000 distinct address rows, or 4,000 orders a day sustained, whichever comes first**

Trigger 3 is the one that was a feeling until it had a number, so here is the arithmetic. At 4,000 orders a day the model gives about 4,400 lookups a day and about 1,320 of them new, which is two thirds of Nominatim's daily cap and 40,000 a month against a chain that holds 162,000. The free chain still works there, but the primary provider has no slack left, and one block puts everything on the second and third. Below about 1,000 orders a day we are using a sixth of one provider's daily cap and there is nothing to decide.

**Which of the three fires first, and when.** Not the volume. Arish at 150 orders a day would need about 27 times growth to reach 4,000, and at any plausible rate that is years away. The one I expect to fire first is the block - it is an event rather than a trend, and if I had to put a date on it I would say more likely than not within two years, which is why the triggers are "any one", not "all three". If the store arrives first it will be the row count that trips, not the order count: the map reads a row for every shop and every saved address even when order volume is flat.

**My choice, today:** stay on the free chain, build the store behind it, and put the self-hosted box on the roadmap with those triggers written down. Not because self-hosting is wrong - because at 150 orders a day in one city it is a standing cost and a standing obligation to solve a problem we do not have yet, and the free chain has roughly a hundred times our current headroom.

---

## The Google audit

Research only. Nothing removed, nothing changed.

The headline is the one worth reading twice: **there is no Google Maps API in this product.** No `google_maps_flutter`, no Maps JavaScript API, no Places, no Directions, no Static Maps, no Google geocoding call anywhere in the app, the packages, the dashboard or the functions. The dashboard map is MapLibre with PMTiles (`web/src/features/map/data/maplibreLoader.ts:22`), which is already ours.

What Google is actually in:

**Sign-in.** `packages/auth/pubspec.yaml:18` and `packages/auth/lib/src/data/google_id_token_source.dart:2,65` show the Google account picker and hand the token to Supabase. `packages/auth/lib/src/data/supabase_auth_backend.dart:90,119,137` is the server side of that. Removing it is a product decision before it is a code change: customers would lose "sign in with Google".

**Push notifications.** `packages/notifications/pubspec.yaml:14` and `packages/notifications/lib/src/data/firebase_push_gateway.dart:1,9` on the device, `supabase/functions/send-push/fcm.ts:11,12,93` on the server, and `app/android/app/src/main/AndroidManifest.xml:46,53` for the notification channel. This is the biggest job of the three: replacing FCM means replacing the push transport end to end.

**Crash reports.** `app/pubspec.yaml:13,14` and `app/lib/main.dart:103,107,111,117,120,128`. Low risk, mostly wiring, and Sentry already runs for the dashboards.

**Keys on disk.** `app/lib/firebase_options.dart:25,33`, `app/android/app/google-services.json:18`, `app/ios/Runner/GoogleService-Info.plist:6`. These disappear with Firebase itself.

**Account deletion.** `supabase/functions/delete-account/index.ts:2` removes the Google or Apple identity, so it stays until the identity provider changes.

**Map links.** `packages/rider/lib/src/domain/rider_stop.dart:38,47` and `web/src/features/admin-orders/domain/order-actions.ts:133` open Google Maps in a browser for directions. These are URLs, not an API: they could point at our own map, or at a `geo:` link that opens whatever the phone already has. Nothing breaks if we leave them for a year.

Two things to notice. First, the map - the thing Ali asked to disconnect Google from - needs nothing done. Second, the Google that remains is **identity, push and crash reporting**, and `docs/hosting-free-tiers-v1.1.md` records push as "AGREED: Firebase" with Ali on 3 Dec 2026. So "disconnect Google" is really three separate decisions, and the push one contradicts a decision he already made. He should hear that before any of it is touched.

---

## What I would do first

1. **Finish the probe.** Add the Geoapify key and run the same probe again, so the second provider is measured rather than assumed. One pull request, no production deploy. This is the only piece of this that is still unknown.
2. **Build the store behind the Worker, in one table, with provenance and one normalisation function.** No map changes, no app changes. Every geocode we already serve starts landing in it, and nothing reads it yet.
3. **Point the map's labels at the store for one surface only** - shop pin addresses - and leave the rest alone. That is the smallest change that proves the store is good enough for the map.
4. **Add the credit lines.** OSM attribution is already in the app; Geoapify's is mandatory on the free plan and has to be added before it serves a single production address.
5. **Write the self-hosting triggers into the roadmap** so the decision is a date and a number rather than an argument later.

---

## What it costs, and what it costs if we are wrong

**The plan above costs nothing per month.** Cloudflare's free tier, three free geocoding providers, one table in the database we already pay for, and my time.

**If we are wrong about the free chain** - a provider blocks us, or the caps bind earlier than modelled - the fallbacks are known and priced: Geoapify's next tier is $59/month for 10,000 calls a day, and the self-hosted box is €15-30/month. Both are a day's work away, and neither needs an app release, because the app only ever knew one endpoint.

**If we are wrong about the licence** - if the store is a Derivative Database and we never published it - the remedy is not a fine, it is publishing the street table under ODbL. That is cheap if the table is clean and expensive if it has been merged with things we cannot publish. Designing the row with that export in mind is the whole mitigation.

**If we self-host too early**, we pay €15-30 a month and take on an import that breaks quietly, for a problem we do not have yet. That is the mistake I am most keen to avoid, because it is the one that looks like progress.

**The one thing I would not do** is point the store at a provider that forbids storing - Google or Mapbox - and then discover it in a terms review after the data is in. That is why the store is OSM-derived only, and why Google stays display-only if it ever comes back.
