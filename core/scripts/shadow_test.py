#!/usr/bin/env python3
"""Mihenk Rust (mihenk-core) vs Node (opsiyonel) sözleşme ve gölge test betiği."""
from __future__ import annotations

import argparse
import json
import sys
import time
import urllib.error
import urllib.request
from typing import Any

DEVICE_ID = "11111111-1111-4111-8111-111111111111"


def req_json(method: str, url: str, body: dict[str, Any] | None = None, timeout: float = 15.0) -> tuple[int, Any, float]:
    data = json.dumps(body).encode("utf-8") if body is not None else None
    headers = {"X-Device-Id": DEVICE_ID, "Accept": "application/json"}
    if data is not None:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    t0 = time.monotonic()
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            raw = r.read().decode("utf-8", errors="replace")
            return r.status, (json.loads(raw) if raw else {}), (time.monotonic() - t0) * 1000
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", errors="replace")
        try:
            parsed = json.loads(raw)
        except Exception:
            parsed = {"raw": raw}
        return e.code, parsed, (time.monotonic() - t0) * 1000


def parse_sse(url: str, payload: dict[str, Any], timeout: float = 45.0) -> tuple[list[tuple[str, dict[str, Any]]], float]:
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=data,
        headers={
            "Content-Type": "application/json",
            "Accept": "text/event-stream",
            "X-Device-Id": DEVICE_ID,
        },
        method="POST",
    )
    events: list[tuple[str, dict[str, Any]]] = []
    t0 = time.monotonic()
    with urllib.request.urlopen(req, timeout=timeout) as r:
        ev_name = "message"
        for raw_line in r:
            line = raw_line.decode("utf-8", errors="replace").rstrip("\r\n")
            if line.startswith("event:"):
                ev_name = line[6:].strip()
            elif line.startswith("data:"):
                raw = line[5:].strip()
                if not raw:
                    continue
                try:
                    events.append((ev_name, json.loads(raw)))
                except json.JSONDecodeError:
                    events.append((ev_name, {"raw": raw}))
                if ev_name in ("done", "error"):
                    break
    return events, (time.monotonic() - t0) * 1000


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--rust-url", default="http://127.0.0.1:8099")
    ap.add_argument("--node-url", default="")
    ap.add_argument("--prompts", nargs="*", default=[])
    args = ap.parse_args()

    rust = args.rust_url.rstrip("/")
    passed = 0
    failed = 0

    def check(name: str, ok: bool, detail: str = "") -> None:
        nonlocal passed, failed
        if ok:
            passed += 1
            print(f"[PASS] {name}" + (f" ({detail})" if detail else ""))
        else:
            failed += 1
            print(f"[FAIL] {name}" + (f" ({detail})" if detail else ""))

    st, h, ms = req_json("GET", f"{rust}/health")
    check("GET /health", st == 200 and h.get("contractVersion") == 2, f"{st}, {ms:.1f}ms, v={h.get('contractVersion')}")

    st, s, ms = req_json("GET", f"{rust}/api/status")
    ups = s.get("upstreams", {}) if isinstance(s, dict) else {}
    check(
        "GET /api/status",
        st == 200 and s.get("v") == 2 and {"pdf", "ses", "atolye"} <= set(ups.keys()),
        f"{st}, {ms:.1f}ms, upstreams={ups}",
    )

    st, t, ms = req_json("GET", f"{rust}/api/tools")
    tools = t.get("tools", []) if isinstance(t, dict) else []
    check("GET /api/tools", st == 200 and len(tools) >= 6, f"{st}, {ms:.1f}ms, count={len(tools)}")

    conv_id = f"shadow-{int(time.time() * 1000)}"
    st, c, ms = req_json("POST", f"{rust}/api/conversations", {"id": conv_id, "title": "Gölge Test Sohbet", "model": "magibu-melez"})
    check("POST /api/conversations", st == 200 and c.get("ok") is True, f"{st}, {ms:.1f}ms")

    st, m, ms = req_json("POST", f"{rust}/api/conversations/{conv_id}/messages", {"role": "user", "content": "Merhaba Mihenk"})
    check("POST /api/conversations/{id}/messages", st == 200 and m.get("ok") is True, f"{st}, {ms:.1f}ms")

    st, ml, ms = req_json("GET", f"{rust}/api/conversations/{conv_id}/messages")
    msgs = ml.get("messages", []) if isinstance(ml, dict) else []
    check("GET /api/conversations/{id}/messages", st == 200 and len(msgs) == 1 and msgs[0].get("content") == "Merhaba Mihenk", f"{st}, {ms:.1f}ms")

    st, fb, ms = req_json("POST", f"{rust}/api/feedback", {"runId": "shadow-run", "rating": 1, "note": "Otomatik gölge testi"})
    check("POST /api/feedback", st == 200 and fb.get("ok") is True, f"{st}, {ms:.1f}ms")

    st, fbl, ms = req_json("GET", f"{rust}/api/feedback")
    items = fbl.get("items", []) if isinstance(fbl, dict) else []
    check("GET /api/feedback", st == 200 and any(x.get("runId") == "shadow-run" for x in items), f"{st}, {ms:.1f}ms")

    st, bad_clip, ms = req_json("GET", f"{rust}/api/ses/tts/..bad!")
    check("GET /api/ses/tts path guard", st == 400, f"{st}, {ms:.1f}ms")

    for p in args.prompts:
        r_events, r_ms = parse_sse(f"{rust}/api/run", {"text": p, "model": "magibu-melez", "agentic": False})
        r_names = [n for n, _ in r_events]
        ok = "start" in r_names and ("done" in r_names or "error" in r_names)
        detail = f"rust={r_ms:.0f}ms events={r_names[:6]}"
        if args.node_url:
            n_events, n_ms = parse_sse(f"{args.node_url.rstrip('/')}/api/run", {"text": p, "model": "magibu-melez"})
            n_names = [n for n, _ in n_events]
            detail += f" | node={n_ms:.0f}ms events={n_names[:6]}"
            ok = ok and ("start" in n_names)
        check(f"SSE /api/run '{p[:24]}'", ok, detail)

    print(f"\nSUMMARY: passed={passed} failed={failed}")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
