# The logs behind the numbers in `docs/map-performance.md`

One file per run and scenario, named `<workflow-run-id>-<scenario>.log`. Each is
the `bench.log` that run's artifact held: the app's own `MAPBENCH_` lines, one per
frame, plus `MAPTILEARRIVED` and the `MAPTILES` request lines they answer, which is
what makes the per-tile-id comparison re-derivable rather than the arrivals alone.

The bench did not put `MAPTILES` in `bench.log` until 5c237b9's follow-up, so the
files here for earlier runs were rebuilt from those runs' own `logcat.txt` with the
filter the bench uses now: same source, same pattern, nothing added. Every
figure in the map performance page that comes from a bench run is re-derivable
from these (the nearest-first table comes from a script in the tree instead), which
is the point of keeping them: the workflow artifacts they came from are kept for 14 days by
`.github/workflows/map-bench.yml`, and a page whose numbers cannot be checked
after that is a page of assertions.

Slow scenarios also carry `<run-id>-<scenario>-network.txt`: the qdisc setup and
its counters after the run, which is where a row's throttle is verified rather
than assumed. A slow row whose shaped interface counted a handful of packets was
not a slow row, and that file is how you tell.

`48178594135-cold-slow-sockets.txt` is the output of `tools/map_conns.py` over that
run's `conns.txt`: how many sockets the app held to the tile host while the first
screen was loading, and when each one opened.

`<run-id>-launch.txt` holds the `am start -W` block from every scenario's
`meta.txt` in that run, because the artifact that carried it lasts fourteen days
and the page's launch column has to outlive it. `TotalTime` is process start to
the first frame. It is not the clock `MAPSHOWN` is on, which starts at Dart main,
and the page prints the two as separate halves rather than adding them.

The delayed plain open boot is `tools/map_bench_open_slow.sh`: the open runs
first, then the connection's phases in the same process, and after that a
best-effort resolver flush and one more phases run (`cold-slow-open-flushed`).
`resolver_flush.txt` is that flush's own output, and the flushed run's `dns_ms`
is the only figure in the boot that can be a cold name lookup at the delay,
because the open before it has already resolved the name. The raw sample file is 550 KB and
stays in the artifact; the count and the first-seen times are the answer.

A recomputation can differ from the page by a millisecond on a given tile, and that
is expected: the request and arrival lines carry logcat's own timestamp, which is
rounded, so 12/2434/1677 reads 123 to 541 in one recomputation and 124 to 541 in
another. Same run, same lines, one millisecond of rounding. Do not go hunting for
a discrepancy that is not there.

These are not phone measurements and nothing here should be quoted as one. The
emulator, its software GL and its network stack are all part of what produced
them.
