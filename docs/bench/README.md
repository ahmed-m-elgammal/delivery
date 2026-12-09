# The logs behind the numbers in `docs/map-performance.md`

One file per run and scenario, named `<workflow-run-id>-<scenario>.log`. Each is
the `bench.log` that run's artifact held: the app's own `MAPBENCH_` lines, one per
frame, plus `MAPTILEARRIVED`, the tile request lines and the camera lines. Every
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
screen was loading, and when each one opened. The raw sample file is 550 KB and
stays in the artifact; the count and the first-seen times are the answer.

These are not phone measurements and nothing here should be quoted as one. The
emulator, its software GL and its network stack are all part of what produced
them.
