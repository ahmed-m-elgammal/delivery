# Map performance: what is measured, and how

The map is the one screen with a real-time budget and, until this lane, not a
single number behind it: every figure the repo had was headless Chrome on
desktop with software GL. This document says what the numbers are, how to
reproduce them, and which of them are not a phone measurement.

## What runs

`.github/workflows/map-bench.yml`, on any pull request that touches the map:

| run | what it is |
| --- | --- |
| `cold-fast` | the real picker, app data cleared, full network speed |
| `warm-fast` | the run straight after `cold-fast`, app data and caches left in place |
| `cold-fast-style` | the style read and parse alone, cold |
| `cold-fast-tiles` | the tiles the first screen needs, timed one by one, no map on screen |
| `cold-slow` | the picker, app data cleared, throttled to `edge` speed + `gprs` delay |
| `cold-slow-style` | the style read and parse at that throttle |
| `cold-slow-tiles` | the same tiles at that throttle |

The build is **profile**, not debug and not release: a release build reports no
frame timings at all, and a debug build is slow enough to measure itself. The
entrypoint is `app/lib/map_bench_main.dart`, which opens the real
`PinPickerScreen`: the same style read, the same font, the same
`PmTilesVectorTileProvider`. Nothing about the map's rendering is stubbed.

## What the numbers mean

- **startup frames**: every frame from the first one until READY, the bench's
  own test below. That test is a colour count in the map's band, and a pin, the
  credit and the grid's own lines can satisfy it with nothing fetched - the
  arrivals section shows `cold-slow` reaching READY with 0 of 40 tiles arrived
  and `cold-fast` with 8 of 35. So a startup figure is frames to the first probe
  that finds those colours, and it is a painted map's frame count only when the
  tiles are quick. The bench does fail a run whose meta never reports
  `map_painted`, but that flag comes from the same probe test, so it does not
  turn the window into a painted map's. What could carry a paint-based window is
  the placeholder share, which bench builds record; see the probe section.
- **READY** is the first pixel probe that finds the map painted: the bench
  reads its own frame, and 8 or more distinct colours over more than 3% of the
  map band is the call. It does not wait for the screen to go quiet, because a
  run that keeps drawing is drawing, and the older quiet rule pushed READY later
  for exactly the runs that were working hardest. The probe reads the map's band
  at pixelRatio 1.0 with every other pixel, every 180 ms while the map is coming
  up, and it is bench-only: it is mounted when the bench installs a reader and it
  is absent from what ships. The probe line in the log carries its own cost, 1.4
  to 2.2 s of raster time on software GL, and that cost is the bench's, not the
  app's.
- **interaction frames**: every frame after the map is up, in an 8 second
  window the script pans three times and taps once inside. Reported separately
  from startup, because a map that is fine at rest and janky under a finger is
  the actual complaint. Read the tail with care: on a throttled run most of
  those frames are late tiles arriving and relaying out, not gesture frames, and
  this window cannot tell the two apart. A gesture-only number needs the pan
  timestamps logged beside the frames, which this build does not do yet.
- Frame times are `p50 / p95 / worst`, never an average: an average hides the
  jank that is the question. Every table states its `n`, and a run with `n`
  below 20 reports its worst frame only: p95 is the max itself until there are
  enough frames for it to mean anything. On a cold start the p95 and the worst
  are the same frame, frame 0, the first composite: quote that one as the first
  frame's raster time and read the p50 for smoothness. No p50 or p95 shows a
  wait either, so a hole in the startup where the app sat idle on the network is
  reported separately, from the frame start times. Each one is a `MAPBENCH_FRAME` line in the raw log,
  with its own build, raster and span time in microseconds.
- **tile time** is measured in its own run with no map on screen, so a warm
  edge cache from the frame run cannot flatter it. It is the whole call: archive
  lookup and range requests. It does not include the decode: the provider
  returns raw bytes, and decoding into geometry and label layout happens later
  on the UI isolate. That decode cost shows up in the frame numbers above, not
  in the tile number, and nothing here should be read as tile-to-pixels.
- **cold** means the app's data was cleared (`pm clear`) before that run, so
  nothing it fetched or parsed is in memory. **warm** is the run immediately
  after `cold-fast`, with nothing clearing data in between; any run in between
  would leave it measuring an installed app with empty caches. The Cloudflare edge
  cache for the archive is not cleared and cannot be from here, so a "cold" run
  still has a warm edge; that is stated on every table rather than assumed away.

## Asserts are not a safety net in this build

`vector_map_tiles` guards some of its own settings with `assert`. Asserts are
compiled out in profile and release, and every number here comes from a profile
build, so a setting outside the range the package allows runs silently and goes
green. `memoryTileDataCacheMaxSize` is one: 9.0.0-beta.9 asserts it is `>= 0`
and `< 100` in `vector_tile_layer.dart`, and a bench at 200 would have measured
a working map on a build that throws in debug. Check the package source before
trusting any green run that touches a package setting.

## What these are not

An x86_64 Android emulator (API 34, `google_apis`, software GL) rasterises on
the CPU. Its frame times are slower than any phone's and its absolute values
mean nothing on a phone. They are a regression detector and a way to compare two
builds of ours against each other. No figure from this workflow is reported as a
phone measurement.

The style and the font are app assets: they stay local at every throttle. Only
tiles cross the network, so a throttled run says what tiles cost and says
nothing about the rest.

## Reproducing it

The workflow runs on its own on a pull request. To run it by hand, build and
install the bench APK on any device with `adb`:

```
cd app
flutter build apk --profile -t lib/map_bench_main.dart \
  --dart-define=MAP_TILES_URL=<the tile worker url> \
  --dart-define=MAP_BENCH_LOCALE=ar \
  --dart-define=MAP_BENCH_MODE=frames
adb install -r build/app/outputs/flutter-apk/app-profile.apk
```

The mode is a compile-time define, so one APK runs one mode: build `frames`,
`style` and `tiles` as three APKs, and uninstall between them, because each
build is signed with its own debug key and an install over the last one is
refused.

Then read the numbers back:

```
adb logcat -c
adb shell am start -W -n com.jaylak.mobile/.MainActivity
# pan the map a few times, then:
adb logcat -d | grep MAPBENCH_ > bench.log
python3 tools/map_bench_report.py <dir with bench.log in a subdirectory>
```

## On a real phone (the procedure that gives the phone figure)

1. Build the bench APK as above, for the phone's own ABI
   (`flutter build apk --profile --target-platform android-arm64 ...`), and
   install it.
2. Force-stop and clear it first (`adb shell pm clear com.jaylak.mobile`) so the
   first launch is cold.
3. Open it, wait for the map to appear, then pan and zoom for ten seconds.
4. Read the two lines of numbers in the top left, just under the screen's
   title: the first line is startup raster p50/p95/worst in milliseconds, the
   second is the same for the whole frame, and the last number is how many
   startup frames were counted. It fills in once the map is up and stops when
   the bench dumps, so read it after the map has drawn.
5. Pull the raw log: `adb logcat -d | grep MAPBENCH_ > bench.log`, and keep it
   with the number. `adb shell dumpsys gfxinfo com.jaylak.mobile` beside it is the platform's own
   view of the process, and it does not corroborate these frames: on the bench
   it reports "Total frames rendered: 1, Janky frames: 1" because it counts the
   platform surface's single first draw, not the Flutter frames the app records.
   Keep it as a record of that draw, not as a second opinion.

What the procedure produces: the first screen's time to the last tile on a real
device at a stated delay, beside the startup frames from step 4. That is the one
figure this page does not have. Everything above it is an emulator under netem,
so it says what the app costs there; a phone on the same stated delay is what
decides whether the path cost measured here is the emulator's stack or something a
customer sees.

Without `adb` the corner readout alone is still a real phone number, and it is
the one to quote.

## What is expected, and what has been ruled out

- The style is not the cost. Measured on its own, three runs on the tester's
  own device: asset read 5 to 6 ms, `jsonDecode` 7 ms, `ThemeReader` 44 to
  48 ms, so 56 to 61 ms for the whole path. On this emulator the same call is
  5 and 7 ms on the `cold-fast-style` rows and 13 ms on the throttled one, the
  same negative result off a faster disk. `cold-fast-style` exists to keep that
  negative result pinned, not to explain a slow start.
- The tiles repeat probe is at the provider level, which is where the archive's
  directory lookups live. It says nothing about the map's own tile disk cache:
  that one is measured separately (a second open in the same process makes 3
  requests instead of 31).

## Nearest-first: where the cliff is

`sortNearest` (packages/location) sorts the vendor list on the client. Measured
by `packages/location/bench/nearest_first_bench.dart`, on two independent
machines, median of nine runs:

| vendors | AOT | JIT |
| --- | --- | --- |
| 100 | 0.38 ms | 0.27 ms |
| 1,000 | 4.6 ms | 1.0 ms |
| 5,000 | 28.0 ms | 2.7 ms |
| 20,000 | 130.0 ms | 9.6 ms |

Both are VM numbers, not a phone's, and neither is "the app's figure": the app
ships AOT, but the JIT came out faster at every size on both machines, so the
AOT number is not a ceiling and the JIT one is not a debug artefact. What the
table does settle is where the ordering stops being free: at 5,000 vendors it is
28 ms once per list build, against a cold open of 31 requests and about 96 KB,
so it is not what the map is waiting on. Past about 20,000 it is 130 ms on the
UI isolate, which is a burst of dropped frames, and that is the point where the
fix is a distance function in Postgres or an isolate, not a faster comparator.
Nothing here justifies moving the ordering into the database today.

## Numbers

### The logs behind these numbers

Every table here that comes from a bench run is built from that run's
`bench.log`, and those logs are committed under `docs/bench/`, one file per run
and scenario, named `<run-id>-<scenario>.log`. Each carries the request lines and
the arrivals, so a per-id pairing can be recomputed from the repository alone. The one table that is not from a
run is the nearest-first one, which comes from
`packages/location/bench/nearest_first_bench.dart` and can be run again by anyone. A reader can re-derive any figure here without
the workflow artifact, which matters because the artifacts are kept for 14 days
and this page is meant to outlive them. Slow scenarios keep their `network.txt`
beside the log, which is the qdisc setup and its counters after the run: that is
where a row's throttle is checked rather than assumed. `docs/bench/README.md` says
which run is which.

Workflow run 48083791945, head 9795e0d, the first run with the guest netem
throttle, the one-probe-at-a-time fix and the per-frame clock. Emulator, API 34,
x86_64, software GL, 824x1830 at 320, Arabic, profile. Throttled rows are
`edge` speed with a `gprs` delay enforced by a netem qdisc inside the guest. The
run fails if that delay is not on the interface; the payload-ratio check prints
as a warning here, because this guest kernel has no `act_police` and a rate
ceiling cannot be installed inside it.
This table is `tools/map_bench_report.py`'s own output over that run's
directories, pasted unchanged. It predates the coverage and tile-arrival
instrumentation: the painted column is empty in it, and the time to the last tile
of the first screen is not in it, because that run did not record either. Both
appear in the next table, from a run that does.

| run | mode | network | cache | samples | startup | interaction | PSS |
| --- | --- | --- | --- | --- | --- | --- | --- |
| cold-fast | frames | speed=full delay=none | cold | first frame 761.1 ms | 17 startup frames, p50 23.3 ms, p95 118.8 ms (2nd worst of 17), worst 761.1 ms, 6 over 33 ms, 4 over 2x p50 | 63 interaction frames, p50 28.6 ms, p95 60.1 ms (4th worst of 63), worst 120.5 ms, 17 over 33 ms, 5 over 2x p50 | 132 MB |
| cold-fast-style | style | speed=full delay=none | cold | style read 5 ms, same call again 0 ms | - | - | 102 MB |
| cold-fast-tiles | tiles | speed=full delay=none | cold | 19 tiles, 141 KiB | 26 / 44 / 52 ms | 102 MB | - |
| cold-slow | frames | speed=edge delay=gprs | cold | first frame 753.8 ms | 68 startup frames, p50 15.8 ms, p95 46.0 ms (4th worst of 68), worst 753.8 ms, 5 over 33 ms, 5 over 2x p50 | 98 interaction frames, p50 19.1 ms, p95 31.0 ms (6th worst of 98), worst 91.3 ms, 3 over 33 ms, 2 over 2x p50 | 139 MB |
| cold-slow-style | style | speed=edge delay=gprs | cold | style read 2 ms, same call again 0 ms | - | - | 101 MB |
| cold-slow-tiles | tiles | speed=edge delay=gprs | cold | 19 tiles, 141 KiB | 533 / 1342 / 1422 ms | 101 MB | - |
| warm-fast | frames | speed=full delay=none | warm | first frame 593.2 ms | 17 startup frames, p50 34.4 ms, p95 150.0 ms (2nd worst of 17), worst 593.2 ms, 9 over 33 ms, 2 over 2x p50 | 27 interaction frames, p50 33.1 ms, p95 157.4 ms (2nd worst of 27), worst 198.2 ms, 14 over 33 ms, 3 over 2x p50 | 126 MB |


### The run that has the coverage numbers

Workflow run 48096027764, head 7632e9a, the first run whose paint probe records
coverage at both ends of the interaction window. Same emulator and settings, and
this table is `tools/map_bench_report.py`'s own output over that run's
directories, pasted unchanged.

| run | mode | network | cache | samples | startup raster | interaction raster | PSS | painted (colours / off-modal) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| cold-fast | frames | speed=full delay=none | cold | first frame 712.3 ms | 28 startup frames, p50 27.7 ms, p95 150.4 ms (2nd worst of 28), worst 712.3 ms, 10 over 33 ms, 4 over 2x p50 | 59 interaction frames, p50 32.2 ms, p95 56.5 ms (4th worst of 59), worst 369.5 ms, 28 over 33 ms, 2 over 2x p50 | 121 MB | READY 14c/0.66, end 8c/0.44 |
| cold-fast-style | style | speed=full delay=none | cold | style read 7 ms, same call again 0 ms | - | - | 98 MB | - |
| cold-fast-tiles | tiles | speed=full delay=none | cold | 19 tiles, 141 KiB | 31 / 50 / 59 ms | 101 MB | - | - |
| cold-slow | frames | speed=edge delay=gprs, download unshaped (the guest kernel has no act_police, so no rate ceiling is possible) | cold | first frame 586.9 ms | 94 startup frames, p50 16.8 ms, p95 29.2 ms (6th worst of 94), worst 586.9 ms, 4 over 33 ms, 4 over 2x p50 | 96 interaction frames, p50 22.0 ms, p95 36.3 ms (6th worst of 96), worst 62.2 ms, 10 over 33 ms, 2 over 2x p50 | 142 MB | READY 9c/0.54, end 19c/0.38 |
| cold-slow-style | style | speed=edge delay=gprs, download unshaped (the guest kernel has no act_police, so no rate ceiling is possible) | cold | style read 13 ms, same call again 0 ms | - | - | 101 MB | - |
| cold-slow-tiles | tiles | speed=edge delay=gprs, download unshaped (the guest kernel has no act_police, so no rate ceiling is possible) | cold | 19 tiles, 141 KiB | 522 / 539 / 543 ms | 101 MB | - | - |
| warm-fast | frames | speed=full delay=none | warm | first frame 895.8 ms | 33 startup frames, p50 42.8 ms, p95 138.6 ms (3rd worst of 33), worst 895.8 ms, 28 over 33 ms, 3 over 2x p50 | 34 interaction frames, p50 37.3 ms, p95 54.5 ms (3rd worst of 34), worst 61.0 ms, 23 over 33 ms, 0 over 2x p50 | 131 MB | READY 9c/0.54, end 10c/0.51 |

The painted column is what the slow row was missing, but the READY reading
cannot carry a quantitative claim. READY is defined as the first probe where
colours reach 8 and off-modal passes 0.03, so 9 colours and 0.54 against 14 and
0.66 are two threshold-crossing samples from two different fill curves, and how
far past the threshold each one landed depends on when its probe happened to
fire. It corroborates the screenshot - the slow map is less drawn at first paint
- and that is all it does. The number that can carry the claim is the share of
the viewport still showing the placeholder colour, which the probe now records
beside the other two and which is published once a run has it.

The end-of-window column is per run and is not compared across runs. On a slow
link the map lags the gesture, so the two runs end over different ground, and
"19 colours against 8" would be comparing two different places rather than two
maps: `cold-fast` reads 14 colours at READY and 8 at the end, which is a camera
that ended over plainer ground, not a map that un-painted itself.

Colours and off-modal are also confounded by what is under the camera, which is
why the probe now records the direct measure beside them: the share of the
viewport still showing the blank map's own colour, which says how painted the
map is without caring what it is showing.

### Tile arrivals, and what "ready" was actually waiting for

Workflow run 48102963427, head e9b6c65, the first run whose log keeps the tile
arrivals. Times are milliseconds from process start, on the same clock as the
frames.

| run | tiles arriving before READY | first arrival | last arrival | READY |
| --- | --- | --- | --- | --- |
| cold-fast | 8 of 40 | 2017 | 7418 | 3121 |
| cold-slow, delay only | 0 of 40 | 3581 | 10323 | 3519 |
| warm-fast | 0 logged | - | - | 2774 |

Two things here that no frame number showed. On the delay-only link not one tile
had arrived when the app called itself ready: the first landed 62 ms after
READY, and the last of the first screen's tiles arrived 10.3 s from process
start against 7.4 s at full speed. That is the bad-connection number the frame
table could not give.

And READY is not "the map is drawn". It fires on the colour count and the
off-modal share, which the pin, the credit and the tile grid's own lines can
satisfy with nothing fetched, which is exactly what happened on the slow run.
That is why its interaction frames describe an emptier map, and it is the reason
the coverage measure matters more than the frame times on that row.

The warm run on that head logs no arrivals because nothing called the provider:
the tiles came from the package's cache. That is not a guarantee a warm run gives.
On ddeedb7 the warm run asked for 5 tiles and logged 5 arrivals, and showed the
over-map spinner for 176 ms while they were outstanding. Those five are not a
cache that missed part of the first screen: they are the bench's own pan. The
first screen at z12 is rows 1673 to 1676 by columns 2430 to 2434 (cold-fast on
the same head asks for exactly that rect), and ddeedb7's warm five are
`12/2430/1679` to `12/2434/1679`, all in one frame, three rows below it. A warm
open costs nothing through the provider until the user touches the map, and then
costs whatever the touched tiles cost.

**The requests after the first screen are the bench's own pan.** In frames mode
`tools/map_bench.sh` runs three `adb shell input swipe` pans and a tap right
after READY: "three pans and a tap: what a customer does the moment the map
appears". Measured on head ab972ea, cold-fast, with the camera logged on every
position change:

- 8 requests, all in one frame at 1750 ms, rows 1674-1675 by cols 2431-2433:
  the first screen, 2x3 plus two partials for a 412x699 viewport at z12.0. All
  8 arrive by 2206 ms, so the whole first screen is 456 ms at full speed.
- the next request is at 3695 ms, then 32 more at one to four per frame while
  the camera glides 19 km over 88 position changes, `hasGesture` set on 87 of
  them. A pan revealing new edge tiles a frame at a time is what a map should
  do.

So the earlier reading of that tail as a serial fetch, "35 sequential round
trips, about 17 s at 500 ms RTT", was measuring the bench's pan and is
withdrawn. The 1.8 s gap between the 8th arrival and the next request is the
three `adb shell input swipe` calls plus process startup on this emulator, not a
stall in the app. Both were artefacts of this script, and neither is a product
cost.

The warm run is the contrast that matters: the same 109 position changes and the
same 19 km glide made 0 requests on ab972ea, because every tile the pan revealed
was already in the package's cache. That is not a rule either: the same pan on
2f527c9 asked for 5, which is what a warm pan costs when the cache does not hold
what the pan reveals. A warm open is free through the provider; a pan is free
only where the cache reaches.

**The delay reaches the tiles, and the evidence is per tile id.** Comparing a
delayed run with an unthrottled one only means something on the same tiles, and
1b65032 gives both, in Map bench 48164771409: `cold-fast` at full speed and
`cold-slow` at 500 ms, same head, same bench, and both logs are in `docs/bench/`
with the request lines this pairing needs. Thirty-five tile ids appear in both. Each one's own
request-to-arrival interval:

| | full speed | 500 ms delay |
| --- | --- | --- |
| median over the 35 ids | 70 ms | 552 ms |
| fastest id | 29 ms | 528 ms |
| slowest id | 309 ms | 3197 ms |

Every one of the 35 is slower under the delay: the median ratio is 9.7, the
smallest is 4.4 (`12/2434/1677`, 124 to 541 ms) and the largest 18.8
(`12/2431/1678`, 29 to 546). So the throttle is on the tile traffic. That the
throttle was on the path at all is checked from the same boot's artifact rather
than assumed: its shaped interface counted 177,262 bytes in 576 packets in
`cold-slow` and 204,660 bytes in 1,524 in `cold-slow-tiles`, and its tiles row is
34 ms at full speed against 538 ms throttled. The
earlier doubt came from comparing the delayed median with the *unthrottled*
spread of first arrivals, 156 to 641 ms, which overlaps it: two overlapping
distributions cannot show that one caused the other, and this comparison can,
because it is the same tile twice.

The delayed run's own median over its 40 requests is 566 ms, and 567, 569, 562,
566 across the four delay runs on four heads.

**The first screen under delay is where the interesting number is.** In Map
bench 48161482077, head b27226f, its eight tiles are requested in one frame at
3057 to 3064 ms from process start, the first lands at 4126 and the last at 6260, so their arrivals spread from 1.1 to 3.2 s
after the request, where the same screen completes in 456 ms end to end at full
speed. Per tile, those eight take 1197 to 3197 ms under the delay, against 528 to
583 ms for the pan's tiles on the same run: two to five and a half delays each,
while a pan tile pays one. So they were not eight concurrent fetches each paying
500 ms - they would have landed together at about 3.6 s from process start, and
the last of them lands at 6.26 s.

What produced that is measured for one of the three candidates and open for the
rest. The eight are not queued behind each other on one connection: at the moment
they are outstanding the app holds eight established sockets to the tile host, all
to the same address and port, where it held one before the request
(`tools/map_conns.py`, read from the guest's own `/proc/net/tcp`). That is one
connection per concurrent tile request, and the same eight are still open at the
end of the sampled window. Their local ports first appear in one sample interval
rather than one per arrival, so those connections were opened together: the setup
was paid eight times at once, not once per response. So a single socket with eight
requests behind it is out, and so is a fetch serialised on connection setup. With
it goes the pool or HTTP/2 change that would have been the fix for either, and
what is left of the spread is on the path rather than in the client.

That count was taken on a run whose throttle did not bite, and the run is kept in
the record because it is why the bench changed. Its shaped interface counted 0
packets in the tiles scenario, 2 in the style one and 6 in this one, against 95 to
177 KB on the boots behind the numbers above; its tiles row came out at 36 ms
against 29 ms at full speed, and its first screen arrived at 1196 to 1447 ms where
the run quoted above arrives at 4126 to 6260. The delay-only check printed that
ratio as a warning and the boot passed. So the count says what the client does
with an undelayed path, not how the delay divides between a connection's setup and
the request on it. The remaining candidates are that setup cost and the emulator's
stack under netem, and neither is measured here.

With the client out of it, what remains is the path, and that belongs beside the
numbers rather than at the end of them. On this emulator a 500 ms delay costs each
of the first screen's eight tiles two to five and a half delays, and the client's
connection handling does not explain it: it opens its eight connections at once and
pays for them in parallel, which is what a client should do. Whether a phone on the
same delay pays the same is not measured here. Nothing on this page times a real
device on a throttled link, and the procedure for doing it is at the end of the
page. So the 3.2 s is an emulator figure, the client is not the cause of it, and
what a customer on a slow connection sees stays unknown until someone runs that
procedure. A reader should not leave this page thinking a 500 ms link costs 3.2 s
on the first screen, and should not go looking in the pmtiles client for it.

One consequence worth stating rather than leaving to be derived: the spinner
clears on the first arrival, gone at 4179 against an arrival at 4126, and the
last of the eight lands at 6260. On a 500 ms link the indicator is up for about 1.1 s and
the map keeps filling for another 2 s. That is the intended behaviour - the grid
fills in progressively and the indicator's job is to say a fetch is out, not to
wait for the screen to be complete - but it does mean the indicator is not a
measure of how much of the map is drawn.

An earlier reading here said the delay never reached the tiles, because their
"median round trip" was 43 ms. That was not a round trip: the interval between
successive request lines in these same runs has a median of 58 to 76 ms, so a gap
between requests was never a fetch time. The 43 ms reading is withdrawn, and so
is the sentence that the slow rows were delay-only until a relay was shown
carrying bytes.

The placeholder-share measure is in the probe but not in this run's numbers: it
reads `-` on `cold-fast`, where the first probe already saw paint and so never
learned the blank colour, and `0.00` on `cold-slow`, which cannot be a fully
covered map when no tile had arrived. Learning the blank colour from the first
unpainted probe is wrong when that probe fires before the map is on screen, and
it is not published until that is fixed.

**The interaction rows are not comparable across speeds.** `cold-slow` looks
faster per interaction frame than `cold-fast`, 19.1 / 31.0 / 91.3 against 28.6 /
60.1 / 120.5, and that is not a faster map: it is an emptier one. On the slow
link fewer detailed tiles have arrived when the pans run, so each frame has less
to rasterise, and the first-paint screenshot of that run shows a small painted
patch with the tile grid still empty around it. Read the slow-network signal
from the tile times, 533 ms against 26, and from the time to the last tile of the
first screen once that number is published. Not from the startup frame count:
that window ends at READY, READY is later in wall time on a slow link, so more
frames accumulate, and the count is elapsed time in disguise rather than a
property of the connection. The interaction row says what a frame costs on a
partly painted map, which is a real thing to know but not a comparison with the
fast run.

The slow rows are a 500 ms delay and nothing else, and they say so in the
report's network column. The same 19 tiles and 141 KiB take 26 ms at full speed
and 533 ms with the delay, and the arithmetic that explains 533 ms is the delay,
not the bytes: the median tile is a z12 tile of about 2.4 KB, which is roughly
580 kbit for 33 ms, so 533 ms is the delay plus a fast transfer. The delay is
the dominant term on tiles this size, which is why the row still describes what a
slow link does to the picker, and why it does not claim a rate ceiling.

Two corrections got this section to that sentence. `tc qdisc ... root` shapes
EGRESS from the guest, and tile payload arrives as ingress, so a root qdisc only
ever shaped the requests and the ACKs: the first "edge" rows were a 500 ms delay
on every request with an unshaped download behind it. And the ingress policer
that was supposed to fix that cannot exist here: the emulator's guest kernel
loads only `sch_htb`, with no `act_police`, no `ifb` and no `act_mirred`, so
neither a `police` filter nor the ifb redirect that would let htb shape ingress
can be installed. Both policer forms were refused with EINVAL and the module
list is in the run's `network.txt`. So the ceiling is not a tuning problem to
solve in the guest; it is unavailable, and the label says delay instead.

The check that guards it now does two things. It fails the run unless the netem
delay is really on the interface, and it compares the same tile in both runs by
its z/x/y: the payload time is the throttled time minus the delay, and the run
fails unless that is at least four times the unthrottled time for that object.
On a delay-only run that comparison is expected to fail, and it does, which is
the honest answer: there is a delay on these tiles and no ceiling.

Two of those checks used to be warnings on a delay-only run, on the reasoning
that a ceiling is what a rate check is for. Both are gates in both modes now,
because the boot that answered the connection question ran its entire slow half at
full speed and went green: 36 ms throttled against 29 ms, a ratio of 1.1 where a
working delay is at least five times, with 0 to 6 packets through the shaped
interface. So the ratio fails the run in either mode, and a second gate reads the
qdisc's own counters after it: a throttled scenario whose shaped interface carried
fewer than five packets did not put its traffic through the throttle, and its row
is not a slow-network measurement.

The socket count comes from a dispatch of its own, the `sample_sockets` input on
the workflow dispatch. The sampler costs an adb round trip every 150 ms on the
host, so the boot that answers the connection question is not the boot whose frames
are quoted in the tables above.

The paint probe blocks the raster thread for 1.4 to 2.2 s on this emulator, so
the frames recorded inside a probe window are not clean measurements of the app.
The report counts them: 16 frames for `cold-fast`, 11 for `cold-slow`, 16 for
`warm-fast`, and none of them in the interaction set. The interaction figures
above are therefore frames that no probe was in flight for.

The probe is bench-only. It is a diagnostic mounted when the bench installs a
reader (`MapTileLog.bandRead`), and nothing that ships reads its own pixels: the
indicator that used to depend on that reading now runs on the provider's own
count, as the spinner section describes.

The style probe now times the same call twice: 5 ms then 0 ms. The first call is
the cold one, so 5 ms is what `MapTheme.load` costs in this build, and the 56 to
61 ms measured on the tester's rig is that build and device, not a cache.

PSS is the total from `dumpsys meminfo`, captured per scenario beside the frames
and parsed into this column.

Every percentile in that table carries the rank it came from, because at 27
frames a p95 is the second worst frame and reads like a percentile when it is
not; the worst frame is printed for every run, and the jank columns count frames
over 33 ms and over twice the p50, which survive a small sample.

One row still says less than it looks like it says. The `tiles` rows are a 3x3
grid at z12 and z15 plus a repeat, 19 tiles at 2.4 KB, not the picker's first
screen, which asks for 8 z12 tiles at 7.4 KB in one frame,
plus whatever a pan reveals afterwards.

### Time to the first request, run by run

The app's own path is two numbers, and they behave differently: how long the map
takes to appear (the archive open and the style read, before any map widget
exists), and how long after that the app finishes the first screen.

The first column is `MAPSHOWN`, the app's own signal: the picker replacing its
pre-map spinner with the map. It is measured on the bench clock, which starts at
Dart's `main`, not at process start: the gap between the two is the guest's own
bring-up and it ranged from 549 to 3,490 ms across the eleven scenarios of one
run, so process start is not a denominator these rows can share. It is not READY,
which is the bench's probe test defined above, and the two are different events.

`am start -W TotalTime`, which the bench records in each run's `meta.txt`, is
process start to the first frame: a different clock, never subtracted from
`MAPSHOWN` and never added to it. Adding the two would count the first frame's
build and raster twice - on 48083791945-cold-fast that frame's span is 1,133,049
us, over a second. Each run's `TotalTime` is committed beside its logs as
`docs/bench/<run-id>-launch.txt`, so it can be checked after the artifact
expires. Process start is carried beside the app clock rather than used as its
origin: on 48211116552 the two put cold-fast at 5,504 and 2,123 ms to the last of
the first screen's tiles, and cold-slow at 7,608 and 6,411.

| head | run | map shown, ms from app start (Dart main) | first request, ms after the map appeared | first arrival, ms after that request | last first-screen tile, ms after the map appeared |
| --- | --- | --- | --- | --- | --- |
| 2f527c9 | cold-fast | 1095 | 581 | 197 | - |
| 2f527c9 | cold-slow | 2851 | 104 | 549 | - |
| dd670d8 | cold-fast | 1354 | 480 | 934 | - |
| dd670d8 | cold-slow | 2912 (first of two attempts in one log; the second read 2776) | 192 | 1113 | - |
| 8d76489 | cold-fast | 2068 | 358 | 309 | - |
| 981a40f | cold-fast | 1960 | 348 | 380 | - |
| 981a40f | cold-slow | 3212 (first of two attempts in one log; the second read 3195) | 223 | 5051 | - |
| ab972ea | cold-fast | 1433 | 315 | 127 | - |
| ab972ea | cold-slow | 3104 | 150 | 1105 | - |
| 1c1eb07 | cold-fast | 4371 | 641 | 271 | - |
| 1c1eb07 | cold-slow | 3182 | 77 | 574 | - |
| ddeedb7 | cold-fast | 2171 | 449 | 297 | - |
| ddeedb7 | cold-slow | 2842 | 156 | 1072 | - |
| ddeedb7 | warm-fast | 1177 | 2601 | 95 | - |
| 531848d | cold-fast | 1239 | 489 | 234 | 884 |
| 531848d | cold-slow | 3373 | 197 | 1051 | 3038 |
| 531848d | warm-fast | 1419 | absent, no tile request logged | - | absent |

The last column is the end-to-end figure and the one a customer feels: from the
map replacing the spinner to the last of the first screen's eight tiles
arriving. On the 500 ms link that is 3,038 ms, so the first screen costs 6,411 ms
from app start, against 2,123 ms on the full-speed link. The open alone is about
half of it.

Two rows carry two figures because two logs hold two startups. On `dd670d8`'s and
`981a40f`'s cold-slow runs the picker is mounted twice in the same process, so
`MAPSHOWN` is logged twice: 2912 at 16:47:14.338 and 2776 at 16:47:21.456 on
`docs/bench/48108122838-cold-slow.log`, and 3212 then 3195 on
`docs/bench/48133253137-cold-slow.log`, whose two `MAPBENCH_SHAPE` lines sit four
seconds apart. Both figures are on the app clock and the second attempt was the
faster one: these rows are two attempts in one log, not a clock problem, and
neither is recomputed. Both are printed rather than one being quietly swapped,
because the row that was there said something the log does not say.

`tools/map_bench_report.py` takes the first `MAPSHOWN` when a log holds more than
one, which is how both of those rows came out as single figures. That is a hole
in the report rather than in the log, and the next head makes the report refuse
or flag a log with more than one `MAPSHOWN` instead of choosing.

The arrival cell on `981a40f` crosses the remount: 5051 ms is the logcat gap from
the first mount's request to an arrival line whose own app clock, 4384 ms,
belongs to the second mount. On that second mount the first request goes out
100 ms after the map appears and its first tile arrives 1089 ms later. On
`dd670d8`'s second mount the same two figures are 114 ms and 564 ms.

Three things this settles, because a 3 s difference between two runs was read
first as a possible regression:

- The request path is 77 to 641 ms across all thirteen cold runs, and the
  largest of them is inside the spread measured before the indicator work
  started (581 ms on 2f527c9). There is no regression in it.
- The warm row is not a cold row and must not be read as one. A warm open
  reaches the provider for nothing at all, so the first logged request is the
  first tile the bench's pan revealed: 2601 ms after the map appeared on
  ddeedb7, against 156 to 641 ms on the cold rows, and its ids sit below the
  first screen's rect. Its 95 ms to the first arrival is that one pan tile's
  round trip, not the first screen's.
- The one large number is 1c1eb07's cold-fast, 4371 ms to the map appearing,
  while the same head's cold-slow run measured 3182 and every other head's
  cold-slow measured 2851 to 3212. A code change would have moved both runs of
  that head. One moved, so it is the emulator.
- The fetch itself is the widest spread of all: the first arrival is 127 to
  1072 ms after the request on the same code and the same link. That is the
  network and the worker, and it is why no single run's time to first tile is
  quoted on its own.

### The archive open, on its own

The open is one request: `bytes=0-16383`, status 206, 16,384 bytes, the file's
header and its root directory. It is the first thing the picker waits on, and on
a delayed link it is most of that wait. Two scenarios measure it and nothing
else, in a process with no map on screen, and the plain one runs first on its
boot because Android's resolver cache is system-wide and survives `pm clear`.

| run | link | archive open | measured by |
| --- | --- | --- | --- |
| 48211116552 cold-fast-open | full speed | 728 ms | the plain open, first on its boot |
| 48211116552 cold-slow-open | 500 ms delay | 3512 ms | the plain open, first on its boot |
| 48211116552 cold-fast-tiles | full speed | 731 ms | the tiles probe's own open, mid-boot |
| 48083791945 cold-fast-tiles | full speed | 578 ms | the same |
| 48096027764 cold-fast-tiles | full speed | 661 ms | the same |
| 48211116552 cold-slow-tiles | 500 ms delay | 2764 ms | the same |
| 48083791945 cold-slow-tiles | 500 ms delay | 2731 ms | the same |
| 48096027764 cold-slow-tiles | 500 ms delay | 2779 ms | the same |

The instrument checks out: 728 ms and 731 ms are the same call measured by two
different builds in two different processes, three milliseconds apart, so the
new probe measures what the published tiles row already measured.

That does not contradict the plain-open probe's 3,512 ms, and the two are not
reconciled into one figure: they are different scenarios in different boots.
3,512 is `MAPBENCH_OPEN_PLAIN`, the archive open called on its own, first thing
after an emulator boot. 3,373 is when the map appeared inside a boot that had
already been through the picker. The app's own open finished at 3,362 ms on that
boot, so the two are 150 ms apart, within 5%, and the difference is the boot
rather than the code path.

The first thing after a boot is not the app's cost. 3512 ms is 748 ms above the
2764 ms the same app pays for the same call on the same link once the boot is
warm, and 1.0 to 1.5 s above the 2056 to 2559 ms the same call costs in a process
that has already handshaked. Nothing in that boot separates the boot's own
network bring-up from the open, which is why the delayed boot now runs the
phases after the plain open: that is the measurement that attributes the
difference, and it is not in yet.

The connection, read in round trips of the link's own 500 ms, from
`cold-slow-open-phases` on 48211116552:

- connect 520 ms, one round trip;
- TLS handshake 1023 ms, two round trips;
- the cold GET 2065 ms, four round trips, which already contains both of those;
- the warm GET, on the connection the probe left open, 522 ms, one round trip.

One 16 KB range request, preceded by three round trips of connection setup, two
of which are the TLS handshake, on a link where each round trip is 500 ms. The
phases are not addends and nothing here adds them: the cold GET contains the
connect and the handshake, which is why the first counted request at 2056 ms and
the probe's own 2065 ms agree to nine milliseconds.

The name lookup is not one of those round trips on this run. It read 78 ms, so
the resolver already held the name; a genuinely cold lookup on the same emulator
read 334 ms at full speed. A delayed run whose lookup comes back under one round
trip is therefore published as a floor for the lookup, never as a cold one.

#### The first screen opens eight connections

The first screen asks for eight tiles and the log carries seven data reads for
them, and each of those seven opened its own connection while a live one sat
idle: the archive's leaf-directory read had reused the connection the open left
and took 519 ms, one round trip. The seven overlap rather than queue - their
headers land in a 41 ms band, and their durations sum to 17,105 ms against a
3,094 ms wall clock - so each is paying a connect, two round trips of handshake
and its request in parallel. That is why the first screen costs 3,094 ms at a
500 ms delay and 253 ms at full speed.

Fewer connections is not the fix: seven requests one after another on a live
connection would be seven round trips, about 3.5 s at this delay, worse than
today. The lever is having a live connection at the moment the first screen goes
out. Whether the app can keep one is not measured yet: the next run logs, per
request, the response's `Connection` header and whether that request opened a
socket, which separates a server closing an idle connection from a client pool
dropping it.

The log prints two counters per request and they answer different questions.
`new_sockets` is how many sockets that request opened: 0 means it reused the
connection before it, which is the reuse question. `sockets` is the client's
running total of sockets opened since it was created, not how many are open now,
so it is what counts the eight connections the screen opened rather than proving
any one of them was reused. `dart:io` does not expose the local port, which would
separate the two facts on its own; `connectionFactory` fires only when a new
connection is needed, so its count is the same fact as the socket count.

### The spinner over an undrawn map

The picker used to keep a spinner over the map until the map's own pixels said
something had been drawn. That probe is gone: a readback cost 1.4 to 2.2 seconds
of frame time on this emulator, and its first reading came back as an already
drawn map (placeholder 0.769, grid 0.004), so it could not see the state it
existed to detect. It failed open three times in this lane - a colour the screen
never shows, a pixel ratio that blended the grid into the land, and a threshold
measured on the wrong end - and each time the spinner cleared over a blank map.

What ships asks nothing and measures nothing. It shows the spinner when, and
only when, at least one tile request is in flight and no bytes have come back,
and it reads that state from the two facts `FirstTileProvider` reports on every
build rather than deciding it once from a timer: how many requests are in
flight, and whether any tile's bytes have arrived. The count rather than the
first outcome, because the first screen goes out as eight requests in one frame
and settling on whichever of them finished first would take the spinner down on
a single transient failure while seven tiles were still coming.

| state | spinner | why |
| --- | --- | --- |
| warm start, the cache covers the whole screen | never shown | nothing reaches the provider, so there is no fetch to report and nothing to flash |
| a warm open, then the user pans | never shown | the spinner is for the initial load; tiles a pan fetches are its own, and a warm open never arrives to clear a spinner anyway |
| cold start, 8 requests in one frame | shown while they are outstanding, cleared on the first arrival | about 456 ms at full speed |
| a device slow to issue its first request | shown when that request finally goes out, however late | the state is re-read on every build, not decided once |
| the user moves the map | never shown, from the first gesture on | the wait it reports is the initial load's, and it cannot tell a pan's tiles from it |
| the first fetch fails, and it was the last one in flight | cleared | a map that is throwing rather than drawing must not hold a spinner over itself |
| one of the first screen's eight fails, seven still in flight | stays up | one transient failure is not the end of the wait |
| no usable network, a request that never comes back | shown, then taken down by the backstop at 20 s | otherwise it would stay for the session |

Two different failures were described on this page as one, and this is where it
said it. A failed archive open does not produce a blank map: the picker never
gets a map widget, so it goes on drawing the wireframe placeholder, a dashed box
labelled `map · dropped pin`. The empty box is the other case: the open
succeeded, the style was read, and every tile of the first screen failed, which
left an empty map with a pin and the credit on it and no words at all. Those two
are drawn by different code, so a reader chasing a blank screen from the first
one was looking in the wrong place. Both end in one notice now, below.

How long the spinner is visible is not a fetch time, and it must not sit in the
same column as one. It leaves on the rebuild that follows the first arrival, so
its visible time is that arrival plus up to one frame, and a startup frame on
this emulator is 500 to 700 ms. cold-fast on 82f5945 is the shape of it: 96 ms
from the request to the first arrival, 640 ms of visible spinner, and the
difference is the frame the clear landed in. Read the arrival figures for the
network and the visibility figures for what a person saw; subtracting one from
the other measures the frame loop, not the link.

The backstop is 20 s so that it can only ever be the no-bytes-at-all case and
never the exit for a map that is still loading. It starts when the map appears,
not when the first request goes out, which means a device slow enough to take
longer than 20 s to issue its first request never shows the spinner at all: the
wait is over by the time a request exists. The blank grid is the safe direction
there. The spinner clears on the
*first* arrival, so the number it has to stay clear of is the first arrival,
which has been 1875 to 5283 ms in the runs that recorded one: 20 s is about four
times the slowest. It is also twice the worst last arrival this lane has
recorded on an unthrottled link, 10.3 s.

One thing this section does not have and will not invent: the first-screen
spread on the same code and the same link runs 5.2 to 10.3 s to the last arrival,
which is why the backstop is sized against the spread and not against a single
run. The slow-link completion used to be on that list and is not any more: the
delay rows above carry their delay, a lone tile paying 528 to 583 ms against 29
to 309 ms for the same tile unthrottled. The first screen's eight pay more than
one delay each, and why is named as open above rather than answered here.

The probe before this one is worth the same line as a screenshot taken at the
wrong moment: a readback cost 1.4 to 2.2 s and its first reading came back as an
already-drawn map, so the measurement outlived the state it existed to measure.

### When the map cannot be drawn

The picker had no state for a map it could not draw, and the four ways it can
fail ended three different ways. They end in one notice now, in the map's place,
in both languages, with a retry that re-opens the archive and re-reads the style
rather than rebuilding the widget:

| what failed | before | now |
| --- | --- | --- |
| the archive open threw | the wireframe placeholder, which reads as a design element rather than a failure | the notice |
| the archive open never came back | the pre-map spinner, forever: nothing bounded that future | the notice, from a 15 s bound on the open |
| the style read failed | the same spinner, forever, for the same reason | the notice |
| the open and the style were fine and every tile of the first screen failed | an empty map with a pin and the credit on it, and no words at all | the notice |

The tiles case is decided on a settle window rather than on an instant: the
outstanding count passes through zero between two requests, so the notice is
armed only after the condition has held for 300 ms. The retry bumps the layer's
key and resets the feed's counts, so the package asks for the first screen again
instead of serving the failure it cached. The picker hides its pin while the
notice is up: a pin in the middle of "the map didn't load" reads as a point on a
map that is not there.

There is no number in this section, and that is the honest state of it: no bench
scenario drives a failing archive or a failing tile host, so the notice's own
cost is not measured, and nothing here is offered as a measurement.

It has since happened on its own, without a scenario built to cause it. Map
check 48214047203 on head fbd8a4f ran a release build on the CI emulator and the
map did not open: the frame that job captured,
`docs/bench/48214047203-map-check-en.png`, is this notice drawn where the map
should be - "The map didn't load." over the retry - with 97.9% of the middle of
the frame one colour and 128 colours in it, against 39 to 52% and 300 or more for
a drawn map. The same head and the same job passed on a rerun, so this is one
failure and one pass on identical code, not a test that was set up to fail. It
is the only evidence in the repository that the failure path runs in a real
build outside a widget test, which is why the frame is kept.

## What the open's bill is made of, and what is not ours

The open itself is one range request for the 16,384 bytes of header and root
directory, and what it costs is the connection in front of it rather than the
bytes: the section above reads that connection in round trips. The style read is
not part of that bill: the style read (2 to 13 ms on the first call and 0 on the
second, per the table above) is not what the open waits on.

The bill this section used to carry - 36 requests, 98,620 bytes, 15 visible
tiles against 35 requested, 82,236 tile bytes with 11,777 in the ring - is
withdrawn. None of it recomputes from a committed run: no committed scenario runs
at the 300 ms round trip those figures were taken on, and the frames logs carry
no byte counts, so there is no artifact behind any of those numbers. Restoring it needs a committed scenario at 300 ms that records bytes per
request; the counting client already produces that for the open, and
`docs/bench/48211116552-cold-slow-open-phases.log` holds nine requests with their
ranges and their byte counts.

The 5,506-byte waste figure goes with it. It was 16,384 bytes read for a
10,751-byte root directory, and the 10,751 is in no committed log, so it does not
survive as a standalone lever either.

The two levers that section named - the double rounding in `vector_map_tiles`'
grid layer and the fixed 16,384-byte header-and-root read in `pmtiles` - are
still true of those packages as read, and both are upstream changes rather than
this app's. Neither is quoted with a number here until a run measures it.
