#!/usr/bin/env python3
"""
OmniPlay Test — 10-Device Concurrent Load & Stream Test (T15, NFR-01, NFR-02).

Zero external dependencies (Python 3.9+ stdlib only).
Works against either a single local Backend (e.g. http://localhost:18080)
or Nginx reverse proxy (1 Backend or 2 Backends Round Robin on http://localhost:8080).

Examples:
  python backend/scripts/tests/load_test_10_devices.py --base-url http://localhost:18080
  python backend/scripts/tests/load_test_10_devices.py --base-url http://localhost:8080 --devices 10 --rounds 3
"""

from __future__ import annotations

import argparse
import collections
import concurrent.futures
import json
import math
import statistics
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from dataclasses import dataclass, field


NFR01_LIMIT_MS = 2000.0  # Login, catalog list, search <= 2s
NFR02_LIMIT_MS = 5000.0  # Media playback start / Range stream <= 5s


@dataclass
class MetricBucket:
    latencies_ms: list[float] = field(default_factory=list)
    errors: int = 0


class MetricsCollector:
    def __init__(self) -> None:
        self._lock = threading.Lock()
        self.buckets: dict[str, MetricBucket] = collections.defaultdict(MetricBucket)
        self.upstreams: collections.Counter[str] = collections.Counter()
        self.error_samples: list[str] = []

    def record(
        self,
        name: str,
        latency_ms: float,
        ok: bool,
        upstream: str | None = None,
        error_detail: str | None = None,
    ) -> None:
        with self._lock:
            bucket = self.buckets[name]
            bucket.latencies_ms.append(latency_ms)
            if not ok:
                bucket.errors += 1
                if error_detail and len(self.error_samples) < 10:
                    self.error_samples.append(f"[{name}] {error_detail}")
            if upstream:
                self.upstreams[upstream] += 1


def http_request(
    base_url: str,
    method: str,
    path: str,
    *,
    token: str | None = None,
    json_body: dict | None = None,
    extra_headers: dict[str, str] | None = None,
    read_body: bool = True,
    timeout: float = 15.0,
) -> tuple[int, dict[str, str], bytes, float]:
    headers: dict[str, str] = {"Accept": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    if extra_headers:
        headers.update(extra_headers)
    data = None
    if json_body is not None:
        headers["Content-Type"] = "application/json; charset=utf-8"
        data = json.dumps(json_body).encode("utf-8")

    req = urllib.request.Request(
        f"{base_url.rstrip('/')}{path}",
        data=data,
        headers=headers,
        method=method,
    )
    t0 = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            body = resp.read() if read_body else b""
            elapsed_ms = (time.perf_counter() - t0) * 1000.0
            resp_headers = {k.lower(): v for k, v in resp.headers.items()}
            return resp.status, resp_headers, body, elapsed_ms
    except urllib.error.HTTPError as exc:
        body = exc.read() if read_body else b""
        elapsed_ms = (time.perf_counter() - t0) * 1000.0
        resp_headers = {k.lower(): v for k, v in exc.headers.items()} if exc.headers else {}
        return exc.code, resp_headers, body, elapsed_ms


def percentile(values: list[float], p: float) -> float:
    if not values:
        return 0.0
    ordered = sorted(values)
    idx = min(len(ordered) - 1, max(0, math.ceil(len(ordered) * p / 100.0) - 1))
    return ordered[idx]


def run_device_worker(
    device_idx: int,
    base_url: str,
    rounds: int,
    run_id: str,
    metrics: MetricsCollector,
    barrier: threading.Barrier,
) -> None:
    email = f"load_d{device_idx}_{run_id}@test.omniplay.local"
    password = "LoadTest!2026"

    # 1. Register (setup)
    try:
        status, headers, _, ms = http_request(
            base_url,
            "POST",
            "/auth/register",
            json_body={
                "email": email,
                "password": password,
                "displayName": f"Load Device {device_idx}",
            },
        )
        ok = status == 201
        metrics.record(
            "POST /auth/register",
            ms,
            ok,
            headers.get("x-upstream-addr"),
            None if ok else f"HTTP {status}",
        )
        if not ok:
            barrier.abort()
            return
    except Exception as exc:
        metrics.record("POST /auth/register", 0.0, False, None, str(exc))
        barrier.abort()
        return

    # 2. Login (NFR-01)
    try:
        status, headers, body, ms = http_request(
            base_url,
            "POST",
            "/auth/login",
            json_body={"email": email, "password": password},
        )
        ok = status == 200
        metrics.record(
            "POST /auth/login",
            ms,
            ok,
            headers.get("x-upstream-addr"),
            None if ok else f"HTTP {status}",
        )
        if not ok:
            barrier.abort()
            return
        token = json.loads(body.decode("utf-8"))["accessToken"]
    except Exception as exc:
        metrics.record("POST /auth/login", 0.0, False, None, str(exc))
        barrier.abort()
        return

    # Synchronize all devices so every round starts as a true simultaneous spike
    try:
        barrier.wait(timeout=30.0)
    except threading.BrokenBarrierError:
        pass

    search_q = urllib.parse.quote("mẫu")

    for r in range(rounds):
        playable_ids: list[str] = []

        # 3. Catalog list (NFR-01)
        try:
            status, headers, body, ms = http_request(
                base_url, "GET", "/catalog?page=0&size=20", token=token
            )
            ok = status == 200
            metrics.record(
                "GET /catalog",
                ms,
                ok,
                headers.get("x-upstream-addr"),
                None if ok else f"HTTP {status}",
            )
            if ok:
                items = json.loads(body.decode("utf-8")).get("items", [])
                playable_ids = [
                    it["id"] for it in items if it.get("type") in ("VIDEO", "MUSIC", "PODCAST")
                ]
        except Exception as exc:
            metrics.record("GET /catalog", 0.0, False, None, str(exc))

        # 4. Catalog search (NFR-01)
        try:
            status, headers, _, ms = http_request(
                base_url,
                "GET",
                f"/catalog/search?q={search_q}&page=0&size=20",
                token=token,
            )
            ok = status == 200
            metrics.record(
                "GET /catalog/search",
                ms,
                ok,
                headers.get("x-upstream-addr"),
                None if ok else f"HTTP {status}",
            )
        except Exception as exc:
            metrics.record("GET /catalog/search", 0.0, False, None, str(exc))

        # 5. Playback metadata + HTTP Range stream & seek (NFR-02)
        if playable_ids:
            media_id = playable_ids[(device_idx + r) % len(playable_ids)]
            try:
                status, headers, _, ms = http_request(
                    base_url, "GET", f"/media/{media_id}/playback", token=token
                )
                ok = status == 200
                metrics.record(
                    "GET /media/{id}/playback",
                    ms,
                    ok,
                    headers.get("x-upstream-addr"),
                    None if ok else f"HTTP {status}",
                )
            except Exception as exc:
                metrics.record("GET /media/{id}/playback", 0.0, False, None, str(exc))

            # Initial Range chunk (playback start)
            try:
                status, headers, body, ms = http_request(
                    base_url,
                    "GET",
                    f"/media/{media_id}/stream",
                    token=token,
                    extra_headers={"Accept": "*/*", "Range": "bytes=0-65535"},
                )
                ok = status == 206 and "content-range" in headers and len(body) > 0
                metrics.record(
                    "GET /media/{id}/stream (Range 206)",
                    ms,
                    ok,
                    headers.get("x-upstream-addr"),
                    None if ok else f"HTTP {status}, bytes={len(body)}",
                )
            except Exception as exc:
                metrics.record("GET /media/{id}/stream (Range 206)", 0.0, False, None, str(exc))

        # 6. Authenticated feature APIs (Playlists + Daily Quests)
        try:
            status, headers, _, ms = http_request(
                base_url, "GET", "/me/playlists?page=0&size=20", token=token
            )
            ok = status == 200
            metrics.record(
                "GET /me/playlists",
                ms,
                ok,
                headers.get("x-upstream-addr"),
                None if ok else f"HTTP {status}",
            )
        except Exception as exc:
            metrics.record("GET /me/playlists", 0.0, False, None, str(exc))

        try:
            status, headers, _, ms = http_request(
                base_url, "POST", "/me/quests/today/ensure", token=token
            )
            ok = status == 200
            metrics.record(
                "POST /me/quests/today/ensure",
                ms,
                ok,
                headers.get("x-upstream-addr"),
                None if ok else f"HTTP {status}",
            )
        except Exception as exc:
            metrics.record("POST /me/quests/today/ensure", 0.0, False, None, str(exc))


def main() -> int:
    parser = argparse.ArgumentParser(description="OmniPlay 10-device concurrent load test (T15)")
    parser.add_argument("--base-url", default="http://localhost:8080", help="Backend or Nginx base URL")
    parser.add_argument("--devices", type=int, default=10, help="Number of concurrent virtual devices")
    parser.add_argument("--rounds", type=int, default=3, help="Number of rounds per device")
    args = parser.parse_args()

    run_id = f"{int(time.time())}_{uuid.uuid4().hex[:6]}"
    metrics = MetricsCollector()
    barrier = threading.Barrier(args.devices)

    print(
        f"Starting T15 load test: base={args.base_url} | devices={args.devices} | rounds={args.rounds}"
    )
    t_start = time.perf_counter()

    with concurrent.futures.ThreadPoolExecutor(max_workers=args.devices) as executor:
        futures = [
            executor.submit(
                run_device_worker, i + 1, args.base_url, args.rounds, run_id, metrics, barrier
            )
            for i in range(args.devices)
        ]
        for fut in concurrent.futures.as_completed(futures):
            fut.result()

    total_sec = time.perf_counter() - t_start

    nfr_limits = {
        "POST /auth/login": NFR01_LIMIT_MS,
        "GET /catalog": NFR01_LIMIT_MS,
        "GET /catalog/search": NFR01_LIMIT_MS,
        "GET /media/{id}/playback": NFR02_LIMIT_MS,
        "GET /media/{id}/stream (Range 206)": NFR02_LIMIT_MS,
    }

    print("\n" + "=" * 96)
    print(
        f"{'Endpoint':<36} {'Count':>6} {'Err':>5} {'Avg ms':>9} {'p50 ms':>9} {'p95 ms':>9} {'Max ms':>9} {'NFR':>7}"
    )
    print("-" * 96)

    total_reqs = 0
    total_errs = 0
    all_nfr_pass = True

    for name in sorted(metrics.buckets.keys()):
        b = metrics.buckets[name]
        count = len(b.latencies_ms)
        total_reqs += count
        total_errs += b.errors
        avg_ms = statistics.fmean(b.latencies_ms) if b.latencies_ms else 0.0
        p50_ms = percentile(b.latencies_ms, 50)
        p95_ms = percentile(b.latencies_ms, 95)
        max_ms = max(b.latencies_ms) if b.latencies_ms else 0.0

        limit = nfr_limits.get(name)
        if limit is None:
            nfr_str = "PASS" if b.errors == 0 else "FAIL"
        else:
            ok = b.errors == 0 and max_ms <= limit
            nfr_str = "PASS" if ok else "FAIL"
            if not ok:
                all_nfr_pass = False
        if b.errors > 0:
            all_nfr_pass = False

        print(
            f"{name:<36} {count:>6} {b.errors:>5} {avg_ms:>9.1f} {p50_ms:>9.1f} {p95_ms:>9.1f} {max_ms:>9.1f} {nfr_str:>7}"
        )

    print("-" * 96)
    err_rate = (total_errs / total_reqs * 100.0) if total_reqs else 0.0
    rps = total_reqs / total_sec if total_sec > 0 else 0.0
    print(
        f"Total requests: {total_reqs} | Errors: {total_errs} ({err_rate:.2f}%) | "
        f"Duration: {total_sec:.2f}s | Throughput: {rps:.1f} req/s"
    )

    if metrics.upstreams:
        print("\nNginx Upstream Distribution (X-Upstream-Addr):")
        for upstream, cnt in metrics.upstreams.most_common():
            print(f"  - {upstream}: {cnt} requests")

    if metrics.error_samples:
        print("\nSample errors:")
        for sample in metrics.error_samples:
            print(f"  - {sample}")

    print("=" * 96)
    if all_nfr_pass and total_reqs > 0:
        print("RESULT: PASS (T15 10-device load test meets NFR-01 <= 2s & NFR-02 <= 5s with 0% errors)")
        return 0

    print("RESULT: FAIL (Errors or NFR latency threshold exceeded)")
    return 1


if __name__ == "__main__":
    sys.exit(main())
