#!/usr/bin/env python3
"""A CONNECT relay that puts a rate ceiling on the download direction.

Usage: rate_proxy.py --port 8888 --rate-kbit 236 [--log out/proxy.log]

The emulator boots with `-http-proxy http://127.0.0.1:<port>`, so the guest's
HTTP and HTTPS traffic arrives here. The app's URL, scheme and TLS are
untouched: this forwards bytes, it does not terminate or rewrite anything. The
ceiling applies to the server-to-client direction, which is the direction the
tiles travel, and it is enforced in userspace with a token bucket, so it needs
no kernel module - the emulator's guest kernel has only sch_htb and cannot
police ingress at all.

Every completed connection is appended to the log as one JSON object with the
bytes it carried and when it ran, so the report can print the server side's own
byte count and elapsed time instead of inferring a rate from the client.
"""
from __future__ import annotations

import argparse
import asyncio
import json
import time


class Bucket:
    """A token bucket in bytes: capacity is one tenth of a second of rate."""

    def __init__(self, rate_kbit: float) -> None:
        self.rate = rate_kbit * 1000 / 8  # bytes per second
        # a twentieth of a second of rate, so a short transfer cannot burst its
        # way past the ceiling: the point is to be provable on one small tile
        self.capacity = max(self.rate / 20, 1500.0)
        self.tokens = self.capacity
        self.stamp = time.monotonic()

    async def take(self, count: int) -> None:
        while count > 0:
            now = time.monotonic()
            self.tokens = min(self.capacity, self.tokens + (now - self.stamp) * self.rate)
            self.stamp = now
            if self.tokens <= 0:
                await asyncio.sleep(0.005)
                continue
            moved = min(self.tokens, count)
            self.tokens -= moved
            count -= moved
            if count:
                await asyncio.sleep(0.005)


async def pump(reader, writer, counter: list[int], bucket: Bucket | None) -> None:
    try:
        while True:
            chunk = await reader.read(65536)
            if not chunk:
                break
            if bucket is not None:
                await bucket.take(len(chunk))
            counter[0] += len(chunk)
            writer.write(chunk)
            await writer.drain()
    except (ConnectionResetError, BrokenPipeError, asyncio.IncompleteReadError):
        pass
    finally:
        try:
            writer.close()
        except OSError:
            pass


async def handle(client_reader, client_writer, args, bucket, log) -> None:
    up = [0]
    down = [0]
    started = time.time()
    target = "?"
    try:
        request = await asyncio.wait_for(client_reader.readuntil(b"\r\n\r\n"), 30)
        lines = request.decode("latin-1").split("\r\n")
        method, where, _ = (lines[0].split(" ") + ["", "", ""])[:3]
        if method.upper() == "CONNECT":
            host, _, port = where.partition(":")
            target = f"{host}:{port or 443}"
            server_reader, server_writer = await asyncio.open_connection(
                host, int(port or 443)
            )
            client_writer.write(b"HTTP/1.1 200 Connection established\r\n\r\n")
            await client_writer.drain()
        else:
            # plain HTTP: forward the request line and headers as they came
            host = "?"
            for header in lines[1:]:
                if header.lower().startswith("host:"):
                    host = header.split(":", 1)[1].strip()
            if ":" in host:
                name, _, port = host.partition(":")
            else:
                name, port = host, "80"
            target = f"{name}:{port}"
            server_reader, server_writer = await asyncio.open_connection(
                name, int(port)
            )
            server_writer.write(request)
            await server_writer.drain()
            up[0] += len(request)
        await asyncio.gather(
            pump(client_reader, server_writer, up, None),
            pump(server_reader, client_writer, down, bucket),
        )
    except (asyncio.TimeoutError, OSError, ValueError) as error:
        target = f"{target} ({type(error).__name__})"
    finally:
        try:
            client_writer.close()
        except OSError:
            pass
        ended = time.time()
        record = {
            "target": target,
            "up": up[0],
            "down": down[0],
            "start": round(started, 3),
            "seconds": round(ended - started, 3),
        }
        if log is not None:
            log.write(json.dumps(record) + "\n")
            log.flush()


async def main_async(args) -> None:
    log = open(args.log, "a", encoding="utf-8") if args.log else None
    # One bucket for the whole relay, not one per connection. Dart opens several
    # connections at once, so a per-connection bucket would give each of them the
    # full rate and the link could move several times the labelled number while
    # every single object stayed under it.
    bucket = Bucket(args.rate_kbit)
    server = await asyncio.start_server(
        lambda r, w: handle(r, w, args, bucket, log), args.host, args.port
    )
    print(f"rate proxy on {args.host}:{args.port} at {args.rate_kbit} kbit", flush=True)
    async with server:
        await server.serve_forever()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8888)
    parser.add_argument("--rate-kbit", type=float, default=236.0)
    parser.add_argument("--log", default="")
    main_args = parser.parse_args()
    try:
        asyncio.run(main_async(main_args))
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
