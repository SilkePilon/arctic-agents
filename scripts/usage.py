#!/usr/bin/env python3
"""How much of each coding agent's plan is used up.

Prints one JSON line and ends; Plans.qml runs it now and then while
something shows it:

    {"plans": [{id, agent, name, at, limits: [{name, used, resets}]}]}

`used` runs from 0 to 1, times are in milliseconds, `at` is when the tool
last heard it. No keys or tokens are read:

    Claude Code   what it keeps in ~/.claude.json
    Codex         the last answer in its newest session file
    Antigravity   `agy usage --json`, its own command

Gemini CLI and OpenCode don't say.
"""

import glob
import json
import os
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from agents import HOME, clean, iso, lines, mtime, now, read


def share(value):
    return round(min(1.0, max(0.0, float(value))), 4)


def limit(name, used, resets):
    # Past its reset nothing is used, even when the tool hasn't asked since.
    over = resets and resets <= now()
    return {"name": name, "used": 0 if over else share(used), "resets": 0 if over else resets}


def span(minutes):
    if not minutes:
        return "Limit"
    return "Week" if minutes >= 7 * 1440 else f"{round(minutes / 1440)} days" if minutes >= 2880 else f"{round(minutes / 60)} hours"


def claude():
    root = os.environ.get("CLAUDE_CONFIG_DIR")
    cached = json.loads(read(root + "/.claude.json" if root else HOME + "/.claude.json") or "{}").get("cachedUsageUtilization") or {}
    said = cached.get("utilization") or {}
    limits = []
    for row in said.get("limits") or []:
        used = row.get("percent_precise", row.get("percent"))
        if used is None:
            continue
        scope = ((row.get("scope") or {}).get("model") or {}).get("display_name")
        # A model's own limit only matters once it is in use.
        if scope and not used:
            continue
        name = "5 hours" if row.get("group") == "session" else "Week"
        limits.append(limit(f"{name}, {clean(scope, 20)}" if scope else name, used / 100, iso(row.get("resets_at"))))
    if not limits:
        for key, name in (("five_hour", "5 hours"), ("seven_day", "Week")):
            row = said.get(key) or {}
            if row.get("utilization") is not None:
                limits.append(limit(name, row["utilization"] / 100, iso(row.get("resets_at"))))
    if limits:
        yield {"id": "claude", "agent": "claude", "name": "Claude", "at": cached.get("fetchedAtMs") or 0, "limits": limits}


def codex():
    root = os.environ.get("CODEX_HOME") or HOME + "/.codex"
    for path in sorted(glob.glob(root + "/sessions/*/*/*/rollout-*.jsonl"), key=mtime, reverse=True)[:5]:
        for row in lines(path):
            said = (row.get("payload") or {}).get("rate_limits")
            if not said:
                continue
            at = iso(row.get("timestamp"))
            limits = []
            for key in ("primary", "secondary"):
                part = said.get(key) or {}
                if part.get("used_percent") is None:
                    continue
                resets = part.get("resets_at") or 0
                resets = resets * 1000 if resets else at + part["resets_in_seconds"] * 1000 if part.get("resets_in_seconds") else 0
                limits.append(limit(span(part.get("window_minutes")), part["used_percent"] / 100, int(resets)))
            if limits:
                yield {"id": "codex", "agent": "codex", "name": "Codex", "at": at, "limits": limits}
                return


def antigravity():
    if not shutil.which("agy"):
        return
    done = subprocess.run(["agy", "usage", "--json"], capture_output=True, text=True, timeout=20, stdin=subprocess.DEVNULL)
    if done.returncode or not done.stdout.lstrip().startswith("{"):
        return
    groups = json.loads(done.stdout)["command"]["data"]["groups"]
    for number, group in enumerate(groups):
        limits = []
        for bucket in group.get("buckets") or []:
            if bucket.get("remaining_fraction") is None:
                continue
            name = {"5h": "5 hours", "weekly": "Week"}.get(bucket.get("window")) or clean(bucket.get("window") or "Limit", 20)
            limits.append(limit(name, 1 - bucket["remaining_fraction"], iso(bucket.get("reset_time"))))
        # The shortest window first, as the others have it.
        limits.sort(key=lambda row: row["name"] != "5 hours")
        # Everyone uses the first group; the rest only count once touched.
        if limits and (number == 0 or any(row["used"] for row in limits)):
            name = clean(group.get("name"), 40).removesuffix(" models").removesuffix(" Models")
            yield {"id": f"antigravity:{number}", "agent": "antigravity", "name": "Antigravity" if number == 0 else name, "at": now(), "limits": limits}


def look():
    found = []
    for reader in (claude, codex, antigravity):
        try:
            found.extend(reader())
        except (OSError, ValueError, KeyError, TypeError, AttributeError, subprocess.SubprocessError) as error:
            # One tool changed its answer: lose that one, not the others.
            print(f"usage: {reader.__name__}: {type(error).__name__}: {error}", file=sys.stderr)
    return found


if __name__ == "__main__":
    print(json.dumps({"plans": look()}, ensure_ascii=False))
