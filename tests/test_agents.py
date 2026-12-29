import importlib.util
import json
import os
import sqlite3
import tempfile
import time
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("agents", Path(__file__).parents[1] / "scripts/agents.py")
agents = importlib.util.module_from_spec(spec)
spec.loader.exec_module(agents)


def iso(ms):
    return time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(ms / 1000)) + ".000Z"


class AgentsTest(unittest.TestCase):
    """A made-up home and /proc with one of each."""

    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.home = Path(self.dir.name) / "home"
        self.proc = Path(self.dir.name) / "proc"
        self.home.mkdir()
        self.proc.mkdir()
        for name in ("CLAUDE_CONFIG_DIR", "CODEX_HOME", "XDG_DATA_HOME"):
            os.environ.pop(name, None)
        agents.HOME, agents.PROC = str(self.home), str(self.proc)
        self.now = agents.now()

    def process(self, pid, argv, parent=1, start="100", cwd="/work/app", files=(), state="S"):
        folder = self.proc / str(pid)
        (folder / "fd").mkdir(parents=True)
        (folder / "stat").write_text(f"{pid} (a) b) {state} {parent} " + "0 " * 17 + f"{start} 0\n")
        (folder / "cmdline").write_text("\0".join(argv) + "\0")
        (folder / "cwd").symlink_to(cwd)
        for i, file in enumerate(files):
            (folder / "fd" / str(i)).symlink_to(file)

    def write(self, path, rows):
        path = self.home / path
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(rows) if isinstance(rows, dict) else "\n".join(json.dumps(r) for r in rows) + "\n")
        return path

    def claude(self, pid, **more):
        self.write(f".claude/sessions/{pid}.json", {
            "pid": pid, "sessionId": f"s{pid}", "cwd": "/work/app", "procStart": "100", "status": "busy", "name": "Fix the bar",
            "nameSource": "auto", "startedAt": self.now - 5000, "statusUpdatedAt": self.now - 1000} | more)

    def look(self):
        return agents.Watcher().look()

    def test_nothing(self):
        self.process(5, ["bash"])
        self.assertEqual(self.look(), [])

    def test_claude_says_what_it_does(self):
        self.process(9, ["kitty"], parent=1)
        self.process(10, ["claude"], parent=9)
        self.claude(10)
        self.write(".claude/projects/-work-app/s10.jsonl", [
            {"type": "assistant", "message": {"model": "claude-x", "usage": {"input_tokens": 5, "cache_read_input_tokens": 95},
                                              "content": [{"type": "tool_use", "id": "a", "name": "Edit", "input": {"file_path": "/work/app/Bar.qml"}}]}},
        ])
        [s] = self.look()
        self.assertEqual((s["state"], s["title"], s["doing"], s["tokens"], s["parents"]), ("busy", "Fix the bar", "Editing Bar.qml", 100, [9]))

    def test_claude_thinks_once_the_tool_answered(self):
        self.process(10, ["claude"])
        self.claude(10)
        self.write(".claude/projects/-work-app/s10.jsonl", [
            {"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "a", "name": "Read", "input": {}}], "model": "claude-x", "usage": {"input_tokens": 1}}},
            {"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "a"}]}},
        ])
        self.assertEqual(self.look()[0]["doing"], "Thinking")

    def test_claude_waiting(self):
        self.process(10, ["claude"])
        self.claude(10, status="waiting", waitingFor="permission prompt")
        [s] = self.look()
        self.assertEqual((s["state"], s["doing"]), ("waiting", "permission prompt"))

    def test_claude_ended_or_pid_reused(self):
        self.claude(10)
        self.process(11, ["other"], start="999")
        self.claude(11)
        self.process(12, ["claude"], state="Z")
        self.claude(12)
        self.assertEqual(self.look(), [])

    def test_stale_idle_sessions_are_left_out(self):
        self.process(10, ["claude"])
        self.claude(10, status="idle", statusUpdatedAt=self.now - agents.STALE_MS - 1000)
        self.process(11, ["claude"])
        self.claude(11, status="idle", nameSource="derived", name="app-3f")
        self.assertEqual([(s["pid"], s["title"]) for s in self.look()], [(11, "")])

    def codex(self, *events):
        path = self.write(".codex/sessions/2026/01/02/rollout-2026-abc.jsonl", [
            {"type": "session_meta", "timestamp": iso(self.now), "payload": {"cwd": "/work/api", "timestamp": iso(self.now)}},
            {"type": "event_msg", "timestamp": iso(self.now), "payload": {"type": "user_message", "message": "Add  tests\nplease"}},
            *[{"type": t, "timestamp": iso(self.now), "payload": p} for t, p in events]])
        self.process(20, ["node", "/usr/bin/codex"])
        self.process(21, ["/usr/lib/codex"], parent=20, files=[path])
        return self.look()

    def test_codex(self):
        [s] = self.codex(("event_msg", {"type": "task_started"}), ("response_item", {"type": "function_call", "name": "apply_patch"}))
        self.assertEqual((s["agent"], s["state"], s["title"], s["cwd"], s["doing"]), ("codex", "busy", "Add tests please", "/work/api", "Editing files"))

    def test_codex_done(self):
        [s] = self.codex(("event_msg", {"type": "task_started"}), ("event_msg", {"type": "task_complete"}))
        self.assertEqual((s["state"], s["doing"]), ("idle", ""))

    def test_codex_asks(self):
        [s] = self.codex(("event_msg", {"type": "task_started"}), ("event_msg", {"type": "exec_approval_request"}))
        self.assertEqual(s["state"], "waiting")

    def test_antigravity(self):
        root = self.home / ".gemini/antigravity-cli"
        (root / "conversations").mkdir(parents=True)
        db = sqlite3.connect(root / "conversation_summaries.db")
        db.execute("create table conversation_summaries (conversation_id, title, preview, last_modified_time, workspace_uris, status,"
                   " not_fully_idle, parent_conversation_id, last_user_input_time)")
        for cid, parent in (("ab-1", ""), ("ab-2", "ab-1")):
            db.execute("insert into conversation_summaries values (?,?,?,?,?,?,?,?,?)",
                       (cid, "Speed it up", "", iso(self.now), '["file:///work/app"]', "CASCADE_RUN_STATUS_RUNNING", 1, parent, iso(self.now)))
            (root / f"conversations/{cid}.db").touch()
        db.commit()
        self.process(30, ["/home/x/.local/bin/agy"], files=[root / "conversations/ab-1.db", root / "conversations/ab-2.db"])
        [s] = self.look()
        self.assertEqual((s["agent"], s["state"], s["title"], s["cwd"]), ("antigravity", "busy", "Speed it up", "/work/app"))

    def test_opencode(self):
        path = self.home / ".local/share/opencode/opencode.db"
        path.parent.mkdir(parents=True)
        db = sqlite3.connect(path)
        db.execute("create table session (id, parent_id, title, directory, time_created, time_updated)")
        db.execute("create table message (id, session_id, data, time_created, time_updated)")
        db.execute("insert into session values ('s', null, 'Docs', '/work/app', ?, ?)", (self.now, self.now))
        db.execute("insert into message values ('m', 's', ?, ?, ?)", (json.dumps({"role": "assistant", "time": {}, "modelID": "m1"}), self.now, self.now))
        db.commit()
        self.assertEqual(self.look(), [])
        self.process(40, ["opencode"])
        [s] = self.look()
        self.assertEqual((s["state"], s["title"], s["model"], s["pid"]), ("busy", "Docs", "m1", 40))

    def test_broken_files_lose_only_that_tool(self):
        self.write(".claude/sessions/1.json", {"pid": "x"})
        (self.home / ".claude/sessions/2.json").write_text("{")
        self.process(10, ["claude"])
        self.claude(10)
        self.assertEqual(len(self.look()), 1)

    def test_time_zones(self):
        self.assertEqual(agents.iso("1970-01-01T01:00:01.5+01:00"), 1500)
        self.assertEqual(agents.iso("nope"), 0)


if __name__ == "__main__":
    unittest.main()
