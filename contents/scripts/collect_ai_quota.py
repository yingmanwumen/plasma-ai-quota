#!/usr/bin/env python3
"""Collect Antigravity and Codex quota + local usage history for plasma-ai-quota."""

import argparse
import concurrent.futures
import json
import os
import sqlite3
import subprocess
import sys
import tempfile
import time
from datetime import datetime, timedelta, timezone

CACHE_DIR = os.path.expanduser("~/.cache/plasma-ai-quota")
CACHE_FILE = os.path.join(CACHE_DIR, "data.json")


def _parse_iso_to_epoch(iso_str):
    if not iso_str:
        return None
    try:
        s = iso_str.strip()
        if s.endswith("Z"):
            s = s[:-1] + "+00:00"
        return int(datetime.fromisoformat(s).timestamp())
    except Exception:
        return None


def _collect_antigravity():
    """Run agy-stats --quota --json and normalize quota, daily, and model stats."""
    agy_bin = os.path.expanduser("~/.local/bin/agy-stats")
    if not os.path.exists(agy_bin):
        agy_bin = "agy-stats"
    try:
        res = subprocess.run(
            [agy_bin, "--quota", "--json"],
            capture_output=True,
            text=True,
            timeout=25,
            check=True,
        )
        raw = json.loads(res.stdout)
    except Exception as exc:
        return {"ok": False, "error": str(exc), "pools": [], "daily": {}, "models": {}}

    pools = []
    for q in raw.get("quota", []):
        pools.append({
            "id": q.get("id", ""),
            "group": q.get("groupName", ""),
            "window": q.get("window", ""),
            "label": q.get("windowLabel", ""),
            "remainingPct": round(float(q.get("remainingPct", 0.0)), 1),
            "usedPct": round(float(q.get("usedPct", 0.0)), 1),
            "resetsAt": _parse_iso_to_epoch(q.get("resetTime")),
        })

    daily = {}
    for day, info in raw.get("daily", {}).items():
        daily[day] = {
            "tokens": int(info.get("total", 0)),
            "requests": int(info.get("steps", 0)),
            "inputTokens": int(info.get("in", 0)),
            "outputTokens": int(info.get("out", 0)),
            "cacheTokens": int(info.get("cache", 0)),
        }

    models = {}
    for name, info in raw.get("models", {}).items():
        if isinstance(info, dict):
            models[name] = {
                "tokens": int(info.get("totalTokens", info.get("total", 0))),
                "requests": int(info.get("requests", info.get("steps", 0))),
                "cacheTokens": int(info.get("cache", 0)),
            }

    top_tools = []
    for tool_name, count in list((raw.get("tools") or {}).items())[:6]:
        top_tools.append({"name": tool_name, "count": int(count)})

    hourly = [{"tokens": 0, "requests": 0} for _ in range(24)]
    for rr in raw.get("recent_requests", []):
        ts_ms = rr.get("ts")
        if ts_ms:
            try:
                hr = datetime.fromtimestamp(float(ts_ms) / 1000.0).astimezone().hour
                hourly[hr]["tokens"] += int(rr.get("total", 0))
                hourly[hr]["requests"] += 1
            except Exception:
                pass

    overall = raw.get("overall", {})
    today = raw.get("today") or {}
    return {
        "ok": True,
        "error": "",
        "pools": pools,
        "daily": daily,
        "hourly": hourly,
        "models": models,
        "topTools": top_tools,
        "today": {
            "tokens": int(today.get("total", 0)),
            "requests": int(today.get("steps", 0)),
            "tools": int(today.get("tools", 0)),
            "cacheTokens": int(today.get("cache", 0)),
        },
        "totals": {
            "tokens": int(overall.get("conversationTokens", 0)),
            "inputTokens": int(overall.get("totalInputTokens", 0)),
            "outputTokens": int(overall.get("totalOutputTokens", 0)),
            "cacheReadTokens": int(overall.get("totalCacheReadTokens", 0)),
            "cacheRate": round(float(overall.get("cacheRate", 0.0)) * 100.0, 1),
            "cacheSavings": round(float(overall.get("cacheSavings", 0.0)) * 100.0, 1),
            "requests": int(overall.get("totalRequests", 0)),
            "subagentRequests": int(overall.get("totalSubagentRequests", 0)),
            "errorRate": round(float(overall.get("errorRate", 0.0)) * 100.0, 1),
            "avgTtftMs": round(float(overall.get("avgTtft", 0.0))),
            "avgTokPerSec": round(float(overall.get("avgTokensPerSecond", 0.0)), 1),
            "medianDurationMs": round(float(overall.get("medianDuration", 0.0))),
            "p95DurationMs": round(float(overall.get("p95Duration", 0.0))),
            "sessions": int(raw.get("total_sessions_count", 0)),
        },
    }


def _collect_codex_rate_limits():
    """Query codex app-server for current 5h and weekly rate limits."""
    codex_bin = os.path.expanduser("~/.local/bin/codex")
    if not os.path.exists(codex_bin):
        codex_bin = "codex"
    try:
        proc = subprocess.Popen(
            [codex_bin, "app-server"],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
    except Exception as exc:
        return {"ok": False, "error": str(exc), "planType": "", "pools": []}

    try:
        msgs = [
            {
                "jsonrpc": "2.0",
                "id": 1,
                "method": "initialize",
                "params": {
                    "clientInfo": {"name": "plasma-ai-quota", "version": "1.0.0"},
                    "capabilities": {},
                },
            },
            {"jsonrpc": "2.0", "method": "initialized", "params": {}},
            {"jsonrpc": "2.0", "id": 2, "method": "account/rateLimits/read", "params": {}},
        ]
        for msg in msgs:
            proc.stdin.write(json.dumps(msg) + "\n")
        proc.stdin.flush()

        deadline = time.monotonic() + 12.0
        result_payload = None
        while time.monotonic() < deadline:
            line = proc.stdout.readline()
            if not line:
                break
            try:
                data = json.loads(line)
            except json.JSONDecodeError:
                continue
            if data.get("id") == 2:
                if "error" in data:
                    return {
                        "ok": False,
                        "error": str(data["error"]),
                        "planType": "",
                        "pools": [],
                    }
                result_payload = data.get("result", {})
                break

        if not result_payload:
            return {"ok": False, "error": "timeout reading rateLimits", "planType": "", "pools": []}

        rl = result_payload.get("rateLimits") or {}
        plan_type = rl.get("planType") or ""
        pools = []
        for key, window_name, label in (
            ("primary", "5h", "5h"),
            ("secondary", "weekly", "Weekly"),
        ):
            w = rl.get(key)
            if isinstance(w, dict):
                used = float(w.get("usedPercent", 0.0))
                pools.append({
                    "id": f"codex-{window_name}",
                    "group": f"Codex ({plan_type})" if plan_type else "Codex",
                    "window": window_name,
                    "label": label,
                    "usedPct": round(used, 1),
                    "remainingPct": round(max(0.0, 100.0 - used), 1),
                    "resetsAt": w.get("resetsAt"),
                })
        return {"ok": True, "error": "", "planType": plan_type, "pools": pools}
    except Exception as exc:
        return {"ok": False, "error": str(exc), "planType": "", "pools": []}
    finally:
        try:
            proc.terminate()
            proc.wait(timeout=2)
        except Exception:
            try:
                proc.kill()
            except Exception:
                pass


def _collect_codex_sqlite():
    """Read local Codex daily usage, model breakdown, and rollout cache/output stats."""
    db_path = os.path.expanduser("~/.codex/state_5.sqlite")
    if not os.path.exists(db_path):
        return {"daily": {}, "models": {}, "totals": {"tokens": 0, "requests": 0, "sessions": 0}}

    daily = {}
    hourly = [{"tokens": 0, "requests": 0} for _ in range(24)]
    models = {}
    total_tokens = 0
    total_sessions = 0
    raw_input = 0
    cache_read = 0
    output_tokens = 0
    reasoning_tokens = 0

    try:
        conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True, timeout=5.0)
        cur = conn.cursor()
        for day, toks, cnt in cur.execute(
            """
            SELECT date(created_at, 'unixepoch', 'localtime') AS d,
                   COALESCE(SUM(tokens_used), 0),
                   COUNT(*)
            FROM threads
            WHERE created_at IS NOT NULL
            GROUP BY d
            ORDER BY d
            """
        ):
            if day:
                daily[day] = {"tokens": int(toks), "requests": int(cnt)}
                total_tokens += int(toks)
                total_sessions += int(cnt)

        for model_name, toks, cnt in cur.execute(
            """
            SELECT COALESCE(NULLIF(model, ''), model_provider, 'unknown') AS m,
                   COALESCE(SUM(tokens_used), 0),
                   COUNT(*)
            FROM threads
            GROUP BY m
            ORDER BY SUM(tokens_used) DESC
            """
        ):
            models[model_name] = {"tokens": int(toks), "requests": int(cnt)}

        for hr_str, toks, cnt in cur.execute(
            """
            SELECT CAST(strftime('%H', created_at, 'unixepoch', 'localtime') AS INTEGER) AS h,
                   COALESCE(SUM(tokens_used), 0),
                   COUNT(*)
            FROM threads
            WHERE created_at IS NOT NULL
            GROUP BY h
            """
        ):
            if hr_str is not None and 0 <= int(hr_str) < 24:
                hourly[int(hr_str)]["tokens"] += int(toks)
                hourly[int(hr_str)]["requests"] += int(cnt)

        rollout_rows = cur.execute(
            "SELECT rollout_path FROM threads WHERE rollout_path IS NOT NULL"
        ).fetchall()
        conn.close()

        for (rpath,) in rollout_rows:
            if not rpath or not os.path.exists(rpath):
                continue
            last_info = None
            try:
                with open(rpath, "r", encoding="utf-8", errors="ignore") as f:
                    for line in f:
                        if '"token_count"' in line:
                            try:
                                d = json.loads(line)
                                if d.get("type") == "event_msg" and (d.get("payload") or {}).get("type") == "token_count":
                                    info = (d.get("payload") or {}).get("info")
                                    if info and info.get("total_token_usage"):
                                        last_info = info["total_token_usage"]
                            except Exception:
                                pass
            except Exception:
                pass
            if last_info:
                raw_input += int(last_info.get("input_tokens", 0))
                cache_read += int(last_info.get("cached_input_tokens", 0))
                output_tokens += int(last_info.get("output_tokens", 0))
                reasoning_tokens += int(last_info.get("reasoning_output_tokens", 0))
    except Exception:
        pass

    uncached_input = max(0, raw_input - cache_read)
    cache_rate = round((cache_read / raw_input) * 100.0, 1) if raw_input > 0 else 0.0
    return {
        "daily": daily,
        "hourly": hourly,
        "models": models,
        "totals": {
            "tokens": total_tokens,
            "inputTokens": uncached_input,
            "cacheReadTokens": cache_read,
            "outputTokens": output_tokens,
            "reasoningTokens": reasoning_tokens,
            "cacheRate": cache_rate,
            "requests": total_sessions,
            "sessions": total_sessions,
        },
    }


def _build_combined_daily(agy_daily, codex_daily):
    all_days = sorted(set(agy_daily.keys()) | set(codex_daily.keys()))
    combined = {}
    for day in all_days:
        a = agy_daily.get(day, {})
        c = codex_daily.get(day, {})
        combined[day] = {
            "tokens": int(a.get("tokens", 0)) + int(c.get("tokens", 0)),
            "requests": int(a.get("requests", 0)) + int(c.get("requests", 0)),
            "agyTokens": int(a.get("tokens", 0)),
            "agyRequests": int(a.get("requests", 0)),
            "codexTokens": int(c.get("tokens", 0)),
            "codexRequests": int(c.get("requests", 0)),
        }
    return combined


def _write_cache(payload):
    os.makedirs(CACHE_DIR, exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(dir=CACHE_DIR, prefix=".data.", suffix=".json")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(payload, f, ensure_ascii=False)
        os.replace(tmp_path, CACHE_FILE)
    except Exception:
        try:
            os.unlink(tmp_path)
        except Exception:
            pass


def collect_all():
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        fut_agy = pool.submit(_collect_antigravity)
        fut_codex_rl = pool.submit(_collect_codex_rate_limits)
        fut_codex_db = pool.submit(_collect_codex_sqlite)
        agy = fut_agy.result()
        codex_rl = fut_codex_rl.result()
        codex_db = fut_codex_db.result()

    # Fallback to cached live data if either provider failed transiently
    prev = {}
    if os.path.exists(CACHE_FILE):
        try:
            with open(CACHE_FILE, "r", encoding="utf-8") as f:
                prev = json.load(f)
        except Exception:
            prev = {}

    if not agy.get("ok") and prev.get("antigravity", {}).get("ok"):
        cached_agy = dict(prev["antigravity"])
        cached_agy["stale"] = True
        cached_agy["error"] = agy.get("error", "")
        agy = cached_agy

    if not codex_rl.get("ok") and prev.get("codex", {}).get("ok"):
        codex_rl = {
            "ok": True,
            "stale": True,
            "error": codex_rl.get("error", ""),
            "planType": prev["codex"].get("planType", ""),
            "pools": prev["codex"].get("pools", []),
        }

    codex = {
        "ok": codex_rl.get("ok", False),
        "stale": codex_rl.get("stale", False),
        "error": codex_rl.get("error", ""),
        "planType": codex_rl.get("planType", ""),
        "pools": codex_rl.get("pools", []),
        "daily": codex_db.get("daily", {}),
        "hourly": codex_db.get("hourly", []),
        "models": codex_db.get("models", {}),
        "totals": codex_db.get("totals", {}),
    }

    payload = {
        "updatedAt": int(time.time()),
        "antigravity": agy,
        "codex": codex,
        "combinedDaily": _build_combined_daily(agy.get("daily", {}), codex.get("daily", {})),
    }
    _write_cache(payload)
    return payload


def main():
    parser = argparse.ArgumentParser(description="Collect AI quota and usage data")
    parser.add_argument("--cached", action="store_true", help="Return cached JSON immediately if present")
    args = parser.parse_args()

    if args.cached and os.path.exists(CACHE_FILE):
        try:
            with open(CACHE_FILE, "r", encoding="utf-8") as f:
                sys.stdout.write(f.read())
                return
        except Exception:
            pass

    payload = collect_all()
    sys.stdout.write(json.dumps(payload, ensure_ascii=False))


if __name__ == "__main__":
    main()
