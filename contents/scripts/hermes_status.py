#!/usr/bin/env python3
"""Hermes Agent status snapshot for the Plasma 6 widget.

Reads the Hermes home directory (default ~/.hermes, or the path in argv[1],
or $HERMES_HOME) — gateway_state.json, config.yaml and state.db in read-only
mode — and prints exactly one JSON object to stdout. Never raises: on any
problem a valid JSON object with "code"/"error" is printed.
"""
from __future__ import annotations

import json
import os
import re
import sqlite3
import sys
import time
import urllib.parse

HOME = os.path.expanduser("~")

PROVIDER_NAMES = {
    "opencode-go": "OpenCode Go",
    "opencode": "OpenCode",
    "nous": "Nous Portal",
    "nous-api": "Nous Portal",
    "openrouter": "OpenRouter",
    "anthropic": "Anthropic",
    "openai-codex": "OpenAI Codex",
    "gemini": "Google AI Studio",
    "zai": "Z.ai",
    "kimi-coding": "Kimi",
    "minimax": "MiniMax",
    "minimax-cn": "MiniMax CN",
    "huggingface": "Hugging Face",
    "nvidia": "NVIDIA NIM",
    "ollama-cloud": "Ollama Cloud",
    "deepinfra": "DeepInfra",
    "kilocode": "KiloCode",
    "ai-gateway": "Vercel AI Gateway",
    "azure-foundry": "Microsoft Foundry",
    "lmstudio": "LM Studio",
    "custom": "Custom endpoint",
    "openai": "OpenAI",
}


def resolve_home():
    """Hermes home: explicit argument > $HERMES_HOME > ~/.hermes."""
    if len(sys.argv) > 1 and sys.argv[1].strip():
        raw = sys.argv[1].strip()
    elif os.environ.get("HERMES_HOME", "").strip():
        raw = os.environ["HERMES_HOME"].strip()
    else:
        raw = os.path.join(HOME, ".hermes")
    return os.path.abspath(os.path.expanduser(raw))


def read_json(path):
    try:
        with open(path, "r", encoding="utf-8") as fh:
            return json.load(fh)
    except Exception:
        return None


def pid_alive(pid):
    try:
        pid = int(pid)
    except Exception:
        return False
    if pid <= 1:
        return False
    try:
        os.kill(pid, 0)
        return True
    except PermissionError:
        return True
    except Exception:
        return False


def parse_config(hermes):
    """Extract model.default and model.provider from config.yaml without PyYAML."""
    model = None
    provider = None
    path = os.path.join(hermes, "config.yaml")
    try:
        in_model = False
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            for raw in fh:
                line = raw.rstrip("\n")
                stripped = line.strip()
                if not stripped or stripped.startswith("#"):
                    continue
                if not line.startswith((" ", "\t")):
                    in_model = stripped == "model:"
                    continue
                if in_model and ":" in stripped:
                    key, _, val = stripped.partition(":")
                    key = key.strip()
                    val = val.split("#", 1)[0].strip().strip('"').strip("'")
                    if key in ("default", "model") and val and model is None:
                        model = val
                    elif key == "provider" and val and provider is None:
                        provider = val
    except Exception:
        pass
    return model or "—", provider or ""


def pretty_provider(pid):
    if not pid:
        return ""
    if pid in PROVIDER_NAMES:
        return PROVIDER_NAMES[pid]
    return " ".join(part.capitalize() if part.isalpha() else part for part in pid.split("-"))


def open_db(path):
    uri = "file:" + urllib.parse.quote(path) + "?mode=ro"
    con = sqlite3.connect(uri, uri=True, timeout=1.0)
    con.row_factory = sqlite3.Row
    return con


def empty_payload(hermes):
    return {
        "ok": False,
        "code": "",
        "error": "",
        "home": hermes,
        "ts": int(time.time()),
        "gateway": {"running": False, "working": False, "state": "unknown", "pid": None},
        "model": "—",
        "provider": "",
        "today": {"in": 0, "out": 0, "total": 0, "cache_read": 0, "cache_hit": 0.0, "sessions": 0, "cost": 0.0},
        "totals": {"sessions": 0, "tokens": 0},
        "sessions": [],
    }


def collect(hermes):
    out = empty_payload(hermes)
    now = time.time()

    if not os.path.isdir(hermes):
        out["code"] = "not_installed"
        out["error"] = "Hermes home not found: %s" % hermes
        return out

    db_path = os.path.join(hermes, "state.db")
    if not os.path.exists(db_path):
        out["code"] = "no_db"
        out["error"] = "state.db not found: %s" % db_path
        return out

    # --- Gateway -------------------------------------------------------
    gw = read_json(os.path.join(hermes, "gateway_state.json")) or {}
    pid = gw.get("pid")
    running = bool(gw.get("gateway_state") == "running" and pid_alive(pid))
    out["gateway"] = {
        "running": running,
        "working": bool(gw.get("active_work")) if running else False,
        "state": (gw.get("gateway_state") or "stopped") if running else "stopped",
        "pid": int(pid) if running else None,
    }

    # --- Model and provider -------------------------------------------
    model, provider = parse_config(hermes)
    out["model"] = model
    out["provider"] = pretty_provider(provider)

    # --- Sessions database --------------------------------------------
    errors = []
    try:
        con = open_db(db_path)
    except Exception as exc:
        out["code"] = "db_error"
        out["error"] = "state.db: %s" % exc
        return out

    try:
        lt = time.localtime(now)
        today_start = time.mktime((lt.tm_year, lt.tm_mon, lt.tm_mday, 0, 0, 0, 0, 0, -1))

        row = con.execute(
            """SELECT COALESCE(SUM(input_tokens), 0) AS tin,
                      COALESCE(SUM(output_tokens), 0) AS tout,
                      COALESCE(SUM(cache_read_tokens), 0) AS cr,
                      COALESCE(SUM(estimated_cost_usd), 0) AS cost,
                      COUNT(*) AS cnt
               FROM sessions
               WHERE archived = 0 AND hidden = 0
                 AND COALESCE(message_count, 0) > 0
                 AND COALESCE(last_activity_at, started_at) >= ?""",
            (today_start,),
        ).fetchone()
        tin, tout, cr, cost, cnt = (row["tin"], row["tout"], row["cr"], row["cost"], row["cnt"])
        denom = tin + cr
        cache_hit = (100.0 * cr / denom) if denom > 0 else 0.0
        out["today"] = {
            "in": int(tin),
            "out": int(tout),
            "total": int(tin + tout),
            "cache_read": int(cr),
            "cache_hit": round(cache_hit, 1),
            "sessions": int(cnt),
            "cost": round(float(cost or 0.0), 4),
        }

        row = con.execute(
            """SELECT COUNT(*) AS cnt,
                      COALESCE(SUM(input_tokens + output_tokens), 0) AS tok
               FROM sessions
               WHERE archived = 0 AND hidden = 0 AND COALESCE(message_count, 0) > 0"""
        ).fetchone()
        out["totals"] = {"sessions": int(row["cnt"]), "tokens": int(row["tok"])}

        rows = con.execute(
            """SELECT id,
                      COALESCE(NULLIF(title, ''), NULLIF(display_name, ''), '') AS title,
                      COALESCE(source, '') AS source,
                      COALESCE(NULLIF(created_source, ''), source, '') AS origin,
                      COALESCE(model, '') AS model,
                      COALESCE(message_count, 0) AS messages,
                      COALESCE(input_tokens, 0) AS tin,
                      COALESCE(output_tokens, 0) AS tout,
                      COALESCE(cache_read_tokens, 0) AS cr,
                      COALESCE(estimated_cost_usd, 0) AS cost,
                      COALESCE(last_activity_at, started_at) AS last,
                      COALESCE(last_activity_description, '') AS descr
               FROM sessions
               WHERE archived = 0 AND hidden = 0 AND COALESCE(message_count, 0) > 0
               ORDER BY COALESCE(last_activity_at, started_at) DESC
               LIMIT 5"""
        ).fetchall()
        sessions = []
        for r in rows:
            last = float(r["last"] or 0)
            title = re.sub(r"\s+", " ", str(r["title"] or "")).strip()
            if len(title) > 90:
                title = title[:89].rstrip() + "…"
            sessions.append(
                {
                    "id": r["id"],
                    "title": title,
                    "source": r["source"],
                    "origin": r["origin"],
                    "model": r["model"],
                    "messages": int(r["messages"]),
                    "tokens": int(r["tin"] + r["tout"]),
                    "input": int(r["tin"]),
                    "output": int(r["tout"]),
                    "cache_read": int(r["cr"]),
                    "cost": round(float(r["cost"] or 0.0), 4),
                    "last": last,
                    "age": max(0, int(now - last)) if last > 0 else None,
                    "description": str(r["descr"] or ""),
                }
            )
        out["sessions"] = sessions
    except Exception as exc:
        errors.append("state.db: %s" % exc)
    finally:
        try:
            con.close()
        except Exception:
            pass

    out["ok"] = not errors
    if errors:
        out["code"] = "db_error"
        out["error"] = "; ".join(errors)
    return out


def main():
    hermes = resolve_home()
    try:
        payload = collect(hermes)
    except Exception as exc:  # last line of defence
        payload = empty_payload(hermes)
        payload["code"] = "internal"
        payload["error"] = str(exc)
    sys.stdout.write(json.dumps(payload, ensure_ascii=False, separators=(",", ":")))
    sys.stdout.write("\n")


if __name__ == "__main__":
    main()
