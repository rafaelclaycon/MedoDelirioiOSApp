#!/usr/bin/env python3
"""Times a new install's first content sync, the old way and the snapshot way.

Replays what ContentUpdateService does on a fresh install, against a real server,
starting from the content bundled in the app (MedoDelirioBrasilia/Resources):

  events    GET v3/update-events/all, then one event at a time: fetch the item for
            every creation the bundle doesn't have and every metadata update,
            download the file of every new sound or song and every replaced file.
  snapshot  GET v4/content-snapshot, then download the missing files (and replaced
            bundled ones) 4 at a time, then GET v3/update-events/<cursor>.

Like the app, item requests reuse one keep-alive connection (URLSession.shared).
The events method opens a new connection per file, as the apps already out there
do (a new URLSession per download). The snapshot method reuses one connection per
parallel download, like the app's single file session; --fresh-file-connections
makes it open one per file instead, to compare. Nothing is written to disk.

Usage:
  python3 scripts/sync/benchmark_first_sync.py                 # both methods, production
  python3 scripts/sync/benchmark_first_sync.py --no-files      # metadata only, light
  python3 scripts/sync/benchmark_first_sync.py --extra-rtt-ms 80 --json results.json

--extra-rtt-ms adds that much per round trip to estimate a slower phone network: one
per request on a reused connection, three on a new one (TCP, TLS, request). It's an
estimate added on top of the measured time, not a real network simulation.

Each run makes about as many requests as one real new install, per method.
"""

import argparse
import gzip
import http.client
import json
import ssl
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import urlsplit

RESOURCES = Path(__file__).resolve().parents[2] / "MedoDelirioBrasilia" / "Resources"
SERVERS = {
    "prod": "https://api.medodelirioios.com/",
    "dev": "https://api.medodelirioios.club/",
    "local": "http://127.0.0.1:8080/",
}
MEDIA = {0: "sound", 1: "author", 2: "song", 3: "musicGenre"}
ITEM_PATH = {"sound": "sound", "author": "author", "song": "song", "musicGenre": "music-genre"}
FILE_FOLDER = {"sound": "sounds", "song": "songs"}
CREATED, METADATA_UPDATED, FILE_UPDATED, DELETED = 0, 1, 2, 3


class Client:
    """Times every request and adds the optional extra round trips."""

    def __init__(self, base_url, extra_rtt_ms):
        self.base = base_url
        self.parts = urlsplit(base_url)
        self.extra_rtt = extra_rtt_ms / 1000
        self.context = ssl.create_default_context()
        self.lock = threading.Lock()
        self.shared = None  # URLSession.shared's keep-alive connection
        self.local = threading.local()  # each download thread's keep-alive connection
        self.requests = []  # (kind, seconds, bytes, status)
        self.extra_shared = 0.0  # estimated latency added to API calls
        self.extra_fresh = 0.0  # and to file downloads

    def _connect(self):
        if self.parts.scheme == "https":
            return http.client.HTTPSConnection(self.parts.hostname, self.parts.port or 443, context=self.context, timeout=60)
        return http.client.HTTPConnection(self.parts.hostname, self.parts.port or 80, timeout=60)

    def _send(self, connection, path):
        connection.request("GET", self.parts.path + path, headers={"Accept-Encoding": "gzip", "User-Agent": "first-sync-benchmark"})
        response = connection.getresponse()
        body = response.read()
        if response.getheader("Content-Encoding") == "gzip":
            body = gzip.decompress(body)
        return response.status, body

    def get_shared(self, kind, path):
        """An API call on the reused connection, like URLSession.shared."""
        start = time.perf_counter()
        new_connection = self.shared is None
        if new_connection:
            self.shared = self._connect()
        try:
            status, body = self._send(self.shared, path)
        except (http.client.HTTPException, OSError):
            # The server closed the idle connection: reconnect, as URLSession would.
            self.shared.close()
            self.shared = self._connect()
            new_connection = True
            status, body = self._send(self.shared, path)
        extra = self.extra_rtt * (3 if new_connection else 1)
        self.extra_shared += extra
        self._record(kind, time.perf_counter() - start + extra, len(body), status)
        return status, body

    def get_reused(self, kind, path):
        """A file download on its thread's keep-alive connection, like the app's one file
        session: over HTTP/1.1 each parallel download keeps a connection of its own."""
        start = time.perf_counter()
        connection = getattr(self.local, "connection", None)
        new_connection = connection is None
        if new_connection:
            connection = self.local.connection = self._connect()
        try:
            status, body = self._send(connection, path)
        except (http.client.HTTPException, OSError):
            connection.close()
            connection = self.local.connection = self._connect()
            new_connection = True
            status, body = self._send(connection, path)
        extra = self.extra_rtt * (3 if new_connection else 1)
        with self.lock:
            self.extra_fresh += extra
        self._record(kind, time.perf_counter() - start + extra, len(body), status)
        return status, body

    def get_fresh(self, kind, path):
        """A file download on a connection of its own, like ContentFileManager."""
        start = time.perf_counter()
        connection = self._connect()
        try:
            status, body = self._send(connection, path)
        finally:
            connection.close()
        extra = self.extra_rtt * 3
        with self.lock:
            self.extra_fresh += extra
        self._record(kind, time.perf_counter() - start + extra, len(body), status)
        return status, body

    def _record(self, kind, seconds, size, status):
        with self.lock:
            self.requests.append((kind, seconds, size, status))


def bundled_ids():
    def ids(name):
        return {item["id"] for item in json.loads((RESOURCES / f"{name}_data.json").read_text())}
    return {"sound": ids("sound"), "author": ids("author"), "song": ids("song"), "musicGenre": ids("musicGenre")}


def download_file(client, media, content_id, reuse_connections=False):
    get = client.get_reused if reuse_connections else client.get_fresh
    status, _ = get("file", f"{FILE_FOLDER[media]}/{content_id}.mp3")
    if status != 200:
        print(f"  file {media} {content_id}: HTTP {status}", file=sys.stderr)


def run_events(client, with_files):
    """ContentUpdateService before the snapshot: every event, one at a time."""
    local = bundled_ids()
    status, body = client.get_shared("events", "api/v3/update-events/all")
    if status != 200:
        sys.exit(f"update-events/all answered {status}")
    events = sorted(json.loads(body), key=lambda e: e["dateTime"])

    deletions = {}
    for event in events:
        if event["eventType"] == DELETED:
            deletions.setdefault(event["contentId"], []).append(event["dateTime"])

    for event in events:
        media, content_id, kind = MEDIA[event["mediaType"]], event["contentId"], event["eventType"]
        if kind != DELETED and any(d > event["dateTime"] for d in deletions.get(content_id, [])):
            continue  # isSupersededByDeletion: settled locally
        if kind == CREATED:
            if content_id in local[media]:
                continue  # already on the device: marked as succeeded
            status, _ = client.get_shared("metadata", f"api/v3/{ITEM_PATH[media]}/{content_id}")
            if status == 404:
                continue  # settleAsGoneFromServer
            if media in FILE_FOLDER and with_files:
                download_file(client, media, content_id)
            local[media].add(content_id)
        elif kind == METADATA_UPDATED:
            client.get_shared("metadata", f"api/v3/{ITEM_PATH[media]}/{content_id}")
        elif kind == FILE_UPDATED:
            if media in FILE_FOLDER and with_files:
                download_file(client, media, content_id)
        else:
            local[media].discard(content_id)
    return len(events)


def run_snapshot(client, with_files, concurrency, reuse_connections):
    """ContentUpdateService with the snapshot: one request, then the files in parallel."""
    local = bundled_ids()
    status, body = client.get_shared("snapshot", "api/v4/content-snapshot")
    if status != 200:
        sys.exit(f"content-snapshot answered {status}: the server doesn't have it yet")
    snapshot = json.loads(body)

    downloads = [("sound", s["id"]) for s in snapshot["sounds"] if s["id"] not in local["sound"]]
    downloads += [("song", s["id"]) for s in snapshot["songs"] if s["id"] not in local["song"]]
    # On a fresh install every bundled row is still bundled, so any replaced one downloads.
    for content_id in snapshot.get("replacedFileIds") or []:
        if content_id in local["sound"]:
            downloads.append(("sound", content_id))
        elif content_id in local["song"]:
            downloads.append(("song", content_id))

    if with_files and downloads:
        with ThreadPoolExecutor(max_workers=concurrency) as pool:
            list(pool.map(lambda d: download_file(client, *d, reuse_connections=reuse_connections), downloads))

    if snapshot.get("cursor"):
        client.get_shared("events", f"api/v3/update-events/{snapshot['cursor']}")
    return len(downloads)


def summarize(name, client, seconds):
    by_kind = {}
    for kind, elapsed, size, _ in client.requests:
        count, total_time, total_size = by_kind.get(kind, (0, 0.0, 0))
        by_kind[kind] = (count + 1, total_time + elapsed, total_size + size)
    return {
        "method": name,
        "seconds": seconds,
        "requests": len(client.requests),
        "bytes": sum(size for _, _, size, _ in client.requests),
        "errors": sum(1 for *_, status in client.requests if status >= 400 and status != 404),
        "by_kind": {k: {"requests": c, "request_seconds": t, "bytes": b} for k, (c, t, b) in by_kind.items()},
    }


def run(name, base_url, extra_rtt_ms, function, *args, parallel_files=1):
    client = Client(base_url, extra_rtt_ms)
    print(f"Running {name}…", flush=True)
    start = time.perf_counter()
    function(client, *args)
    seconds = time.perf_counter() - start
    # The estimated latency is in each request's time but not in the clock. API calls run
    # one after another, so theirs adds up; parallel downloads overlap theirs.
    seconds += client.extra_shared + client.extra_fresh / parallel_files
    return summarize(name, client, seconds)


def print_report(results, extra_rtt_ms):
    def mb(size):
        return f"{size / 1_048_576:.1f} MB"

    print()
    if extra_rtt_ms:
        print(f"Includes an estimated {extra_rtt_ms} ms per round trip on top of the measured time.")
    for result in results:
        print(f"{result['method']:>9}: {result['seconds']:7.1f} s  {result['requests']:5} requests  {mb(result['bytes']):>9}"
              + (f"  {result['errors']} errors" if result["errors"] else ""))
        for kind, numbers in sorted(result["by_kind"].items()):
            print(f"{'':>11}{kind:<9} {numbers['requests']:5} requests  {numbers['request_seconds']:7.1f} s of request time  {mb(numbers['bytes']):>9}")
    if len(results) == 2 and results[1]["seconds"] > 0:
        old, new = results
        print(f"\nSnapshot is {old['seconds'] / new['seconds']:.1f}× faster: {old['seconds'] - new['seconds']:.1f} s saved, "
              f"{old['requests'] - new['requests']} fewer requests.")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--server", default="prod", help="prod, dev, local or a base URL ending in /")
    parser.add_argument("--method", choices=["both", "events", "snapshot"], default="both")
    parser.add_argument("--no-files", action="store_true", help="skip the MP3 downloads in both methods")
    parser.add_argument("--concurrency", type=int, default=4, help="parallel downloads for the snapshot (the app uses 4)")
    parser.add_argument("--fresh-file-connections", action="store_true",
                        help="open a connection per file in the snapshot too, as the app did before it reused one session")
    parser.add_argument("--extra-rtt-ms", type=float, default=0, help="estimated extra latency per round trip")
    parser.add_argument("--json", type=Path, help="also write the results to this file")
    args = parser.parse_args()

    base_url = SERVERS.get(args.server, args.server)
    with_files = not args.no_files
    print(f"Server: {base_url}" + ("" if with_files else "  (no file downloads)"))

    results = []
    if args.method in ("both", "events"):
        results.append(run("events", base_url, args.extra_rtt_ms, run_events, with_files))
    if args.method in ("both", "snapshot"):
        results.append(run("snapshot", base_url, args.extra_rtt_ms, run_snapshot, with_files, args.concurrency,
                           not args.fresh_file_connections, parallel_files=args.concurrency))

    print_report(results, args.extra_rtt_ms)
    if args.json:
        args.json.write_text(json.dumps({"server": base_url, "files": with_files, "extra_rtt_ms": args.extra_rtt_ms, "results": results}, indent=2))
        print(f"Wrote {args.json}")


if __name__ == "__main__":
    main()
