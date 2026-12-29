#!/usr/bin/env python3
"""Coding agents at work on this machine: Claude Code, Codex, Antigravity,
Gemini CLI and OpenCode.

Reads the files these tools keep about their own sessions; never writes to
them and never talks to the network. Sessions.qml runs it only while
something shows agents. It prints one JSON line when the picture changes:

    {"sessions": [{id, agent, title, cwd, state, since, started, doing,
                   model, tokens, pid, parents}]}

state is "busy", "waiting" (it asked you something) or "idle". Times are in
milliseconds. `parents` are the processes above it, nearest first, so the
shell can find the window it lives in.

    agents.py            stream, until the reader goes away
    agents.py --once     print once
"""

import glob
import json
import os
import re
import sqlite3
import sys
import time

HOME = os.environ.get("HOME", "")
PROC = os.environ.get("ARCTIC_PROC", "/proc")
# An idle session nobody has touched for this long is not news any more.
STALE_MS = 3 * 3600 * 1000
TAIL = 96 * 1024
FAST, SLOW, NONE = 2.0, 4.0, 8.0


def now():
    return int(time.time() * 1000)


def read(path, mode="r"):
    try:
        with open(path, mode) as f:
            return f.read()
    except OSError:
        return b"" if "b" in mode else ""


def mtime(path):
    try:
        return os.stat(path).st_mtime_ns
    except OSError:
        return 0


def iso(text):
    """ISO time to milliseconds, 0 when it isn't one."""
    m = re.match(r"(\d{4})-(\d\d)-(\d\d)[T ](\d\d):(\d\d):(\d\d)(?:\.(\d+))?(Z|[+-]\d\d:?\d\d)?", text or "")
    if not m:
        return 0
    import calendar
    seconds = calendar.timegm(tuple(int(m[i]) for i in range(1, 7)) + (0, 0, 0))
    zone = m[8]
    if zone and zone != "Z":
        digits = zone[1:].replace(":", "")
        seconds -= (1 if zone[0] == "+" else -1) * (int(digits[:2]) * 3600 + int(digits[2:]) * 60)
    return seconds * 1000 + int((m[7] or "0")[:3].ljust(3, "0"))


def clean(text, limit=80):
    line = " ".join((text or "").split())
    return line if len(line) <= limit else line[:limit - 1].rstrip() + "…"


def lines(path, size_limit=TAIL):
    """The JSON lines at the end of a transcript, newest first."""
    try:
        with open(path, "rb") as f:
            f.seek(0, 2)
            size = f.tell()
            f.seek(max(0, size - size_limit))
            data = f.read()
    except OSError:
        return
    rows = data.split(b"\n")
    for row in reversed(rows if size <= size_limit else rows[1:]):
        if row.startswith(b"{"):
            try:
                yield json.loads(row)
            except ValueError:
                continue


# ── Processes ──

def stat(pid):
    """(parent, start time) of a process, or None when it is gone."""
    text = read(f"{PROC}/{pid}/stat")
    if not text:
        return None
    fields = text[text.rfind(")") + 2:].split()
    # A zombie has ended, only its parent hasn't noticed.
    return None if fields[0] == "Z" else (int(fields[1]), fields[19])


def parents(pid):
    found = []
    while len(found) < 12:
        s = stat(pid)
        if not s or s[0] <= 1:
            break
        pid = s[0]
        found.append(pid)
    return found


class Processes:
    """Which agents run. Every process is looked at twice at most: right after
    a fork it still carries its parent's name."""

    NAMES = {"codex": "codex", "agy": "antigravity", "antigravity": "antigravity", "gemini": "gemini", "opencode": "opencode"}

    def __init__(self):
        self.seen = {}
        self.agents = {}

    def classify(self, pid):
        argv = [a for a in read(f"{PROC}/{pid}/cmdline").split("\0") if a]
        if not argv:
            return None
        words = [os.path.basename(argv[0])]
        # `node /usr/bin/gemini`: the script is the program.
        if re.match(r"(node|bun|deno|python[\d.]*)$", words[0]):
            words = [os.path.basename(a) for a in argv[1:4] if not a.startswith("-")][:1]
        for word in words:
            name = self.NAMES.get(re.sub(r"\.(c|m)?js$", "", word))
            if name:
                return (name, argv)
        return None

    def scan(self):
        pids = {int(n) for n in os.listdir(PROC) if n.isdigit()}
        for gone in self.seen.keys() - pids:
            del self.seen[gone]
            self.agents.pop(gone, None)
        for pid in pids:
            looks = self.seen.get(pid, 0)
            if looks >= 2:
                continue
            self.seen[pid] = looks + 1
            found = self.classify(pid)
            if found:
                self.agents[pid] = found
            else:
                self.agents.pop(pid, None)
        # A launcher and the program it started are one agent: keep the child.
        children = {stat(pid)[0] for pid in self.agents if stat(pid)}
        return {pid: a for pid, a in self.agents.items()
                if not (pid in children and any(s and s[0] == pid and self.agents[c][0] == a[0]
                                                for c in self.agents if (s := stat(c))))}


def open_files(pid, pattern):
    found = set()
    try:
        for fd in os.scandir(f"{PROC}/{pid}/fd"):
            try:
                target = os.readlink(fd.path)
            except OSError:
                continue
            m = re.search(pattern, target)
            if m:
                found.add(target)
    except OSError:
        pass
    return found


def working_dir(pid):
    try:
        return os.readlink(f"{PROC}/{pid}/cwd")
    except OSError:
        return ""


# ── What a tool call looks like in words ──

def doing(tool, args=None):
    args = args if isinstance(args, dict) else {}
    name = (tool or "").lower()
    path = args.get("file_path") or args.get("path") or args.get("notebook_path") or args.get("filePath") or ""
    file = os.path.basename(path) if isinstance(path, str) else ""
    if name in ("bash", "shell", "exec_command", "run_shell_command", "local_shell_call", "run_command"):
        return clean(args.get("description") or "Running a command", 60)
    if name in ("edit", "write", "multiedit", "notebookedit", "apply_patch", "replace", "write_file"):
        return "Editing " + (file or "files")
    if name in ("read", "read_file", "view_image"):
        return "Reading " + (file or "files")
    if name in ("grep", "glob", "ls", "list_directory", "search_file_content", "toolsearch"):
        return "Searching"
    if name in ("websearch", "webfetch", "web_search", "web_fetch", "google_web_search"):
        return "Browsing the web"
    if name in ("agent", "task", "spawn_agent") or name.endswith("delegate_task"):
        return "Starting a subagent"
    if name in ("askuserquestion", "exitplanmode", "request_user_input"):
        return "Asking you"
    if name in ("todowrite", "taskcreate", "taskupdate", "update_plan"):
        return "Planning"
    if name.startswith("mcp__"):
        return clean("Using " + name.split("__")[1].replace("_", " ").replace("-", " "), 60)
    return clean("Using " + tool, 60) if tool else ""


# ── One reader per tool ──

class Cached:
    """Parses a file again only when it has changed."""

    def __init__(self):
        self.kept = {}

    def get(self, key, stamp, parse):
        old = self.kept.get(key)
        if old and old[0] == stamp:
            return old[1]
        value = parse()
        self.kept[key] = (stamp, value)
        return value

    def only(self, keys):
        for key in self.kept.keys() - keys:
            del self.kept[key]


class Claude:
    """~/.claude/sessions/<pid>.json says who runs and whether it is busy; the
    transcript says with what."""

    def __init__(self):
        self.root = os.environ.get("CLAUDE_CONFIG_DIR") or HOME + "/.claude"
        self.files = Cached()
        self.transcripts = Cached()
        self.paths = {}

    def transcript(self, session):
        sid = session["sessionId"]
        if sid not in self.paths:
            slug = re.sub(r"[^A-Za-z0-9]", "-", session.get("cwd", ""))
            path = f"{self.root}/projects/{slug}/{sid}.jsonl"
            if not os.path.exists(path):
                path = next(iter(glob.glob(f"{self.root}/projects/*/{sid}.jsonl")), "")
            if not path:
                return ""
            self.paths[sid] = path
        return self.paths[sid]

    def activity(self, path):
        # One big tool result can push the last message out of the tail.
        return self.scan(path, TAIL) or self.scan(path, 16 * TAIL) or {"doing": "", "model": "", "tokens": 0}

    @staticmethod
    def scan(path, size):
        found = {"doing": "", "model": "", "tokens": 0}
        answered = set()
        settled = False
        for row in lines(path, size):
            if row.get("isSidechain"):
                continue
            if row.get("type") == "call-started" and not settled and row.get("toolUseId") not in answered:
                settled = True
                found["doing"] = doing(row.get("name"), row.get("input"))
            message = row.get("message") if isinstance(row.get("message"), dict) else {}
            content = message.get("content") if isinstance(message.get("content"), list) else []
            if row.get("type") == "user":
                answered.update(c.get("tool_use_id") for c in content if isinstance(c, dict))
            if row.get("type") != "assistant":
                continue
            if not settled:
                settled = True
                calls = [c for c in content if isinstance(c, dict) and c.get("type") == "tool_use" and c.get("id") not in answered]
                found["doing"] = doing(calls[-1].get("name"), calls[-1].get("input")) if calls else "Thinking"
            usage = message.get("usage")
            if usage and message.get("model", "").startswith("claude"):
                found["model"] = message["model"]
                found["tokens"] = sum(usage.get(k) or 0 for k in ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens"))
                return found
        return None

    def sessions(self, _):
        try:
            names = [e for e in os.scandir(self.root + "/sessions") if e.name.endswith(".json")]
        except OSError:
            return
        self.files.only({e.name for e in names})
        for entry in names:
            session = self.files.get(entry.name, mtime(entry.path), lambda: self.parse(entry.path))
            if not session:
                continue
            alive = stat(session["pid"])
            if not alive or str(session.get("procStart", alive[1])) != alive[1]:
                continue
            path = self.transcript(session)
            status = session.get("status", "idle")
            busy = status in ("busy", "running")
            waiting = not busy and status != "idle"
            more = self.transcripts.get(session["sessionId"], mtime(path), lambda: self.activity(path)) if path else {}
            name = session.get("name") or ""
            # Made up from the folder: the folder is shown already.
            title = "" if session.get("nameSource") == "derived" else name
            yield {
                "id": "claude:" + session["sessionId"], "agent": "claude", "title": clean(title), "cwd": session.get("cwd", ""),
                "state": "waiting" if waiting else "busy" if busy else "idle",
                "since": session.get("statusUpdatedAt") or session.get("startedAt") or 0,
                "started": session.get("startedAt") or 0,
                "doing": more.get("doing", "") if busy else clean(session.get("waitingFor") or "Waiting for you") if waiting else "",
                "model": more.get("model", ""), "tokens": more.get("tokens", 0), "pid": session["pid"],
            }

    @staticmethod
    def parse(path):
        try:
            data = json.loads(read(path))
        except ValueError:
            return None
        return data if isinstance(data, dict) and isinstance(data.get("pid"), int) and isinstance(data.get("sessionId"), str) else None


class Codex:
    """The rollout files a running codex has open."""

    PATTERN = r"/sessions/.*rollout-.*\.jsonl$"

    def __init__(self):
        self.root = os.environ.get("CODEX_HOME") or HOME + "/.codex"
        self.heads = {}
        self.tails = Cached()

    def head(self, path):
        """Folder, title and start, from the first lines; they never change."""
        if path in self.heads:
            return self.heads[path]
        found = {"cwd": "", "title": "", "started": 0}
        try:
            with open(path, encoding="utf-8", errors="replace") as f:
                for _, line in zip(range(40), f):
                    try:
                        row = json.loads(line)
                    except ValueError:
                        continue
                    payload = row.get("payload") or {}
                    if row.get("type") == "session_meta":
                        found["cwd"] = payload.get("cwd", "")
                        found["started"] = iso(payload.get("timestamp") or row.get("timestamp"))
                    elif payload.get("type") == "user_message":
                        found["title"] = clean(payload.get("message"))
                        self.heads[path] = found
                        break
        except OSError:
            pass
        return found

    def tail(self, path):
        found = {"state": "idle", "since": 0, "doing": "", "model": "", "tokens": 0}
        decided = False
        for row in lines(path):
            payload = row.get("payload") or {}
            kind = payload.get("type", "")
            if not decided:
                if kind in ("task_complete", "turn_complete", "turn_aborted"):
                    found["since"] = iso(row.get("timestamp"))
                    decided = True
                elif kind.endswith("_approval_request") or kind in ("request_user_input", "elicitation_request"):
                    found.update(state="waiting", since=iso(row.get("timestamp")), doing="Waiting for you")
                    decided = True
                elif kind in ("task_started", "turn_started"):
                    found.update(state="busy", since=iso(row.get("timestamp")), doing=found["doing"] or "Thinking")
                    decided = True
                elif not found["doing"] and kind in ("function_call", "custom_tool_call", "local_shell_call"):
                    found["doing"] = doing(payload.get("name") or kind)
            if kind == "token_count" and not found["tokens"]:
                usage = ((payload.get("info") or {}).get("last_token_usage")) or {}
                found["tokens"] = usage.get("total_tokens") or 0
            if row.get("type") == "turn_context" and not found["model"]:
                found["model"] = payload.get("model", "")
            if decided and found["model"] and found["tokens"]:
                break
        if found["state"] == "idle":
            found["doing"] = ""
        return found

    def sessions(self, processes):
        for pid, (agent, _) in processes.items():
            if agent != "codex":
                continue
            for path in open_files(pid, self.PATTERN):
                head = self.head(path)
                yield {"id": "codex:" + os.path.basename(path)[8:-6], "agent": agent, "pid": pid,
                       "title": head["title"], "cwd": head["cwd"] or working_dir(pid), "started": head["started"],
                       **self.tails.get(path, mtime(path), lambda: self.tail(path))}


def query(path, sql, args=()):
    """Rows of someone else's database, read-only; nothing when it is busy."""
    try:
        db = sqlite3.connect("file:" + path.replace("?", "%3f").replace("#", "%23") + "?mode=ro", uri=True, timeout=0.2)
        try:
            return db.execute(sql, args).fetchall()
        finally:
            db.close()
    except sqlite3.Error:
        return []


def database_stamp(path):
    return (mtime(path), mtime(path + "-wal"))


class Antigravity:
    """Each running agy holds the conversation it works on open; the summary
    beside it has the title and the state."""

    PATTERN = r"/conversations/[0-9a-f-]+\.db$"

    def __init__(self):
        self.summaries = Cached()

    @staticmethod
    def rows(path):
        found = {}
        for cid, title, preview, changed, folders, status, busy, parent, asked in query(path, (
                "select conversation_id, title, preview, last_modified_time, workspace_uris, status, not_fully_idle,"
                " parent_conversation_id, last_user_input_time from conversation_summaries order by last_modified_time desc limit 40")):
            status = (status or "").upper()
            try:
                folder = (json.loads(folders) or [""])[0]
            except (ValueError, IndexError, TypeError):
                folder = ""
            state = "waiting" if "WAIT" in status or "BLOCK" in status else "busy" if busy or "RUNNING" in status else "idle"
            found[cid] = {
                "title": clean(title or preview), "cwd": re.sub(r"^file://", "", folder), "state": state, "parent": parent,
                "since": iso(asked) if state == "busy" else iso(changed), "started": iso(asked),
            }
        return found

    def sessions(self, processes):
        for pid, (agent, _) in processes.items():
            if agent != "antigravity":
                continue
            for path in open_files(pid, self.PATTERN):
                summary = os.path.dirname(os.path.dirname(path)) + "/conversation_summaries.db"
                cid = os.path.basename(path)[:-3]
                row = self.summaries.get(summary, database_stamp(summary), lambda: self.rows(summary)).get(cid)
                if not row or row["parent"]:
                    continue
                yield {"id": "antigravity:" + cid, "agent": agent, "pid": pid, "title": row["title"],
                       "cwd": row["cwd"] or working_dir(pid), "state": row["state"], "since": row["since"], "started": row["started"],
                       "doing": "Working" if row["state"] == "busy" else "Waiting for you" if row["state"] == "waiting" else "",
                       "model": "", "tokens": 0}


class Gemini:
    """Gemini CLI writes each chat to ~/.gemini/tmp/<project>/chats."""

    def __init__(self):
        self.root = HOME + "/.gemini"
        self.projects = Cached()
        self.chats = Cached()

    def folder(self, cwd):
        path = self.root + "/projects.json"
        try:
            known = self.projects.get(path, mtime(path), lambda: json.loads(read(path)).get("projects", {}))
        except (ValueError, AttributeError):
            known = {}
        return known.get(cwd, "")

    @staticmethod
    def parse(path):
        try:
            data = json.loads(read(path))
        except ValueError:
            # Newer versions write one JSON object per line.
            data = {"messages": list(reversed(list(lines(path))))}
        messages = [m for m in data.get("messages", []) if isinstance(m, dict) and m.get("type")] if isinstance(data, dict) else []
        first = next((m for m in messages if m["type"] == "user"), {})
        text = first.get("content", "")
        if isinstance(text, list):
            text = " ".join(p.get("text", "") for p in text if isinstance(p, dict))
        last = messages[-1] if messages else {}
        return {"title": clean(text if isinstance(text, str) else ""), "started": iso(data.get("startTime", "") if isinstance(data, dict) else ""),
                "asked": last.get("type") == "user", "model": last.get("model", "")}

    def sessions(self, processes):
        for pid, (agent, _) in processes.items():
            if agent != "gemini":
                continue
            cwd = working_dir(pid)
            chats = glob.glob(f"{self.root}/tmp/{self.folder(cwd)}/chats/session-*") if self.folder(cwd) else []
            path = max(chats, key=mtime, default="")
            chat = self.chats.get(path, mtime(path), lambda: self.parse(path)) if path else {}
            changed = mtime(path) // 1_000_000
            busy = chat.get("asked", False) or now() - changed < 6000
            yield {"id": f"gemini:{pid}", "agent": agent, "pid": pid, "title": chat.get("title", ""), "cwd": cwd,
                   "state": "busy" if busy else "idle", "since": changed, "started": chat.get("started", 0),
                   "doing": "Working" if busy else "", "model": chat.get("model", ""), "tokens": 0}


class OpenCode:
    """OpenCode keeps every session in one database."""

    def __init__(self):
        self.path = (os.environ.get("XDG_DATA_HOME") or HOME + "/.local/share") + "/opencode/opencode.db"
        self.kept = Cached()

    def rows(self):
        found = []
        for sid, title, folder, created, updated in query(self.path, (
                "select id, title, directory, time_created, time_updated from session"
                " where parent_id is null and time_updated > ? order by time_updated desc limit 8"), (now() - STALE_MS,)):
            last = query(self.path, "select data, time_updated from message where session_id = ? order by time_created desc limit 1", (sid,))
            try:
                message = json.loads(last[0][0]) if last else {}
            except ValueError:
                message = {}
            done = bool((message.get("time") or {}).get("completed") or message.get("error"))
            found.append({"sid": sid, "title": clean(title), "cwd": folder, "started": created, "updated": max(updated, last[0][1] if last else 0),
                          "open": bool(message) and not (message.get("role") == "assistant" and done), "model": message.get("modelID") or ""})
        return found

    def sessions(self, processes):
        pids = [pid for pid, (agent, _) in processes.items() if agent == "opencode"]
        if not pids:
            return
        folders = {working_dir(pid): pid for pid in pids}
        for row in self.kept.get(self.path, database_stamp(self.path), self.rows):
            # A session left open by one that was killed says so for ever.
            busy = row["open"] and now() - row["updated"] < 10 * 60000
            yield {"id": "opencode:" + row["sid"], "agent": "opencode", "pid": folders.get(row["cwd"], pids[0]), "title": row["title"],
                   "cwd": row["cwd"], "state": "busy" if busy else "idle", "since": row["updated"], "started": row["started"],
                   "doing": "Working" if busy else "", "model": row["model"], "tokens": 0}


class Watcher:
    def __init__(self):
        self.processes = Processes()
        self.readers = [Claude(), Codex(), Antigravity(), Gemini(), OpenCode()]
        self.chains = {}

    def look(self):
        running = self.processes.scan()
        found = []
        for reader in self.readers:
            try:
                found.extend(reader.sessions(running))
            except (OSError, ValueError, KeyError, TypeError, AttributeError) as error:
                # A tool changed its files: lose that one, not the others.
                print(f"agents: {type(reader).__name__}: {error}", file=sys.stderr)
        limit = now() - STALE_MS
        found = [s for s in found if s["state"] != "idle" or s["since"] > limit]
        for s in found:
            if s["pid"] not in self.chains:
                self.chains[s["pid"]] = parents(s["pid"])
            s["parents"] = self.chains[s["pid"]]
        for pid in self.chains.keys() - {s["pid"] for s in found}:
            del self.chains[pid]
        order = {"waiting": 0, "busy": 1, "idle": 2}
        # Oldest first within a state, so rows don't trade places as they work.
        found.sort(key=lambda s: (order[s["state"]], -s["since"] if s["state"] == "idle" else s["started"], s["id"]))
        return found


def main():
    watcher = Watcher()
    if "--once" in sys.argv:
        print(json.dumps({"sessions": watcher.look()}, ensure_ascii=False))
        return
    shell = os.getppid()
    last = None
    while os.getppid() == shell:
        sessions = watcher.look()
        text = json.dumps({"sessions": sessions}, ensure_ascii=False)
        if text != last:
            last = text
            print(text, flush=True)
        time.sleep(FAST if any(s["state"] != "idle" for s in sessions) else SLOW if sessions else NONE)


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, BrokenPipeError):
        os._exit(0)
