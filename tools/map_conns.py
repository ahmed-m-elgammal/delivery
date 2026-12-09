#!/usr/bin/env python3
"""Count the map's sockets from a bench run's conns.txt.

tools/map_bench.sh samples /proc/net/tcp and /proc/net/tcp6 on the guest while a
sampled run is in flight. Those two files hold every socket in the guest, with no
uid column, and the addresses are hex in host byte order, which is the reliable
way to read them backwards. This turns a sample file into a count per remote
address and uid: the number the connection question needs.

Usage: tools/map_conns.py out/cold-slow/conns.txt [remote ip]

With no address it picks the remote that holds the most established sockets,
which during the first screen is the tile host. A sample with no rows prints as
a refusal, not as zero sockets, because a guest that will not read the file and
a guest with no connections are different answers.
"""

from __future__ import annotations

import collections
import ipaddress
import sys
from pathlib import Path

ESTABLISHED = "01"


def decode(address: str) -> ipaddress.IPv4Address | ipaddress.IPv6Address:
    raw = bytes.fromhex(address)
    if len(raw) == 4:
        return ipaddress.ip_address(raw[::-1])
    # tcp6: sixteen bytes, each 32-bit group little-endian, so the file reads
    # backwards in groups rather than in one run
    words = [raw[at : at + 4][::-1] for at in range(0, 16, 4)]
    packed = b"".join(words)
    if packed[:12] == b"\x00" * 10 + b"\xff\xff":
        return ipaddress.ip_address(packed[12:])
    return ipaddress.ip_address(packed)


def samples(path: Path) -> list[dict]:
    out: list[dict] = []
    current: dict | None = None
    for line in path.read_text(errors="replace").splitlines():
        if line.startswith("--- "):
            current = {"ts": int(line[4:]), "rows": []}
            out.append(current)
            continue
        if current is None:
            continue
        fields = line.split()
        if len(fields) < 10 or not fields[0].endswith(":"):
            continue
        current["rows"].append(fields)
    return out


def main(argv: list[str]) -> int:
    path = Path(argv[1] if len(argv) > 1 else "conns.txt")
    if not path.exists():
        print(f"{path} is not there, so there is no count to read")
        return 1
    taken = samples(path)
    if not taken:
        print(f"{path} holds no samples")
        return 1
    empty = sum(1 for sample in taken if not sample["rows"])
    if empty:
        print(f"{empty} of {len(taken)} samples carry no rows: the guest refused the file")
    if empty == len(taken):
        print("the count is unavailable, not zero")
        return 1

    counts: dict[tuple[str, str], list[int]] = {}
    for sample in taken:
        seen: collections.Counter = collections.Counter()
        for fields in sample["rows"]:
            remote, _, port = fields[2].rpartition(":")
            if fields[3] != ESTABLISHED:
                continue
            try:
                seen[(fields[7], str(decode(remote)))] += 1
            except ValueError:
                continue
        for key in set(counts) | set(seen):
            counts.setdefault(key, []).append(seen.get(key, 0))

    peak = max(counts, key=lambda key: max(counts[key]))
    uid, remote = peak if len(argv) <= 2 else (peak[0], argv[2])
    series = counts[peak] if len(argv) <= 2 else counts.get((peak[0], remote), [])
    span = (taken[-1]["ts"] - taken[0]["ts"]) / 1000
    print(f"{len(taken)} samples over {span:.2f} s, about {span / max(len(taken) - 1, 1) * 1000:.0f} ms apart")
    print(f"uid {uid}, remote {remote}, established sockets per sample")
    previous = None
    for sample, count in zip(taken, series):
        if count != previous:
            print(f"  +{(sample['ts'] - taken[0]['ts']) / 1000:6.3f} s  {count}")
            previous = count
    # When each local port first appears is when that connection was opened, and
    # that is the number that separates paying for eight connections at once from
    # paying for them one per response: the second would show one new port per
    # arrival, the first shows them in one sample.
    opened: dict[str, int] = {}
    for index, sample in enumerate(taken):
        for fields in sample["rows"]:
            if fields[3] != ESTABLISHED or fields[7] != uid:
                continue
            try:
                if str(decode(fields[2].rpartition(":")[0])) != remote:
                    continue
            except ValueError:
                continue
            opened.setdefault(fields[1].rpartition(":")[2], index)
    print(f"distinct local ports: {len(opened)}")
    for port, index in sorted(opened.items(), key=lambda item: item[1]):
        print(f"  +{(taken[index]['ts'] - taken[0]['ts']) / 1000:6.3f} s  port {port} opens")
    stamps = sorted(set(opened.values()))
    print(f"opened in {len(stamps)} of {len(taken)} samples: {stamps}")
    if len(stamps) == 1 or (len(stamps) == 2 and stamps[0] == 0):
        print("all of them were opened together, inside one sample interval")
    else:
        print("they were opened at different times, so read the order against the arrivals")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
