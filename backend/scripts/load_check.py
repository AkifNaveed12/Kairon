"""Load & rate-limit check against a running API.

    uv run python scripts/load_check.py --base http://localhost:8000 --rps 100 --seconds 10 [--token <bearer>]

Fires a fixed request rate at /health (no DB) and /ready (one DB round trip) and reports throughput,
latency percentiles and error codes. With --token it also bursts an authenticated read endpoint to
confirm the per-user limiter answers 429 instead of letting one client overload the server.
"""

import argparse
import asyncio
import statistics
import time
from collections import Counter

import httpx


async def _fire(client: httpx.AsyncClient, path: str, rps: int, seconds: int, headers: dict[str, str]) -> None:
    lat: list[float] = []
    codes: Counter[str] = Counter()

    async def one() -> None:
        t = time.perf_counter()
        try:
            r = await client.get(path, headers=headers)
            codes[str(r.status_code)] += 1
        except httpx.HTTPError as exc:
            codes[type(exc).__name__] += 1
        lat.append((time.perf_counter() - t) * 1000)

    tasks = []
    start = time.perf_counter()
    for i in range(rps * seconds):  # open-loop: requests start on schedule whether or not earlier ones finished
        await asyncio.sleep(max(0.0, start + i / rps - time.perf_counter()))
        tasks.append(asyncio.create_task(one()))
    await asyncio.gather(*tasks)
    wall = time.perf_counter() - start
    q = statistics.quantiles(lat, n=100)
    print(
        f"{path:<28} sent={len(lat)} achieved={len(lat) / wall:6.1f} req/s  "
        f"p50={q[49]:7.1f}ms p95={q[94]:7.1f}ms p99={q[98]:7.1f}ms  codes={dict(codes)}"
    )


async def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--base", default="http://localhost:8000")
    p.add_argument("--rps", type=int, default=100)
    p.add_argument("--seconds", type=int, default=10)
    p.add_argument("--token")
    a = p.parse_args()
    limits = httpx.Limits(max_connections=500, max_keepalive_connections=100)
    async with httpx.AsyncClient(base_url=a.base, timeout=30, limits=limits) as client:
        await _fire(client, "/health", a.rps, a.seconds, {})
        await _fire(client, "/ready", a.rps, a.seconds, {})
        if a.token:
            await _fire(client, "/api/v1/goals", 30, 6, {"Authorization": f"Bearer {a.token}"})
        r = await client.get("/health")
        print("after load: /health", r.status_code)


if __name__ == "__main__":
    asyncio.run(main())
