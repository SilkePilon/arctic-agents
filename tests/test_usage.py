import json
import os
import stat
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "../scripts"))
import usage

LATER = "2999-01-01T00:00:00Z"


class UsageTest(unittest.TestCase):
    def setUp(self):
        self.home = tempfile.TemporaryDirectory()
        self.addCleanup(self.home.cleanup)
        for patch in (mock.patch.object(usage, "HOME", self.home.name),
                      mock.patch.dict(os.environ, {"PATH": self.home.name}, clear=True)):
            patch.start()
            self.addCleanup(patch.stop)

    def write(self, path, text):
        path = os.path.join(self.home.name, path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(text)
        return path

    def claude(self, said):
        self.write(".claude.json", json.dumps({"cachedUsageUtilization": {"fetchedAtMs": 5, "utilization": said}}))
        return list(usage.claude())

    def test_nothing_installed(self):
        self.assertEqual(usage.look(), [])

    def test_claude(self):
        plans = self.claude({"limits": [
            {"group": "session", "percent": 3, "percent_precise": 2.8, "resets_at": LATER},
            {"group": "weekly", "percent": 38, "resets_at": LATER},
            {"group": "weekly", "percent": 0, "resets_at": LATER, "scope": {"model": {"display_name": "Fable"}}},
            {"group": "weekly", "percent": 12, "resets_at": LATER, "scope": {"model": {"display_name": "Opus"}}}]})
        self.assertEqual([(row["name"], row["used"]) for row in plans[0]["limits"]], [("5 hours", 0.028), ("Week", 0.38), ("Week, Opus", 0.12)])
        self.assertEqual(plans[0]["at"], 5)

    def test_claude_older_shape(self):
        plans = self.claude({"five_hour": {"utilization": 50, "resets_at": LATER}, "seven_day": None})
        self.assertEqual([(row["name"], row["used"]) for row in plans[0]["limits"]], [("5 hours", 0.5)])

    def test_a_past_reset_counts_as_unused(self):
        plans = self.claude({"five_hour": {"utilization": 90, "resets_at": "2001-01-01T00:00:00Z"}})
        self.assertEqual(plans[0]["limits"][0], {"name": "5 hours", "used": 0, "resets": 0})

    def test_codex(self):
        row = {"timestamp": LATER, "type": "event_msg", "payload": {"type": "token_count", "rate_limits": {
            "primary": {"used_percent": 12.5, "window_minutes": 300, "resets_in_seconds": 60},
            "secondary": {"used_percent": 40, "window_minutes": 10080, "resets_at": 32472144000}}}}
        self.write(".codex/sessions/2026/12/28/rollout-a.jsonl", json.dumps(row) + "\n")
        limits = list(usage.codex())[0]["limits"]
        self.assertEqual([(r["name"], r["used"]) for r in limits], [("5 hours", 0.125), ("Week", 0.4)])
        self.assertEqual(limits[0]["resets"], usage.iso(LATER) + 60000)

    def test_antigravity(self):
        answer = {"command": {"data": {"groups": [
            {"name": "Gemini Models", "buckets": [
                {"window": "weekly", "remaining_fraction": 0.93, "reset_time": LATER},
                {"window": "5h", "remaining_fraction": 0.73, "reset_time": LATER}]},
            {"name": "Claude and GPT models", "buckets": [{"window": "5h", "remaining_fraction": 1}]}]}}}
        path = self.write("agy", "#!/bin/sh\necho '" + json.dumps(answer) + "'\n")
        os.chmod(path, os.stat(path).st_mode | stat.S_IXUSR)
        plans = list(usage.antigravity())
        self.assertEqual(len(plans), 1)
        self.assertEqual([(r["name"], r["used"]) for r in plans[0]["limits"]], [("5 hours", 0.27), ("Week", 0.07)])

    def test_a_broken_tool_loses_only_itself(self):
        path = self.write("agy", "#!/bin/sh\necho no\n")
        os.chmod(path, 0o755)
        self.write(".claude.json", json.dumps({"cachedUsageUtilization": {"utilization": {"five_hour": {"utilization": 1, "resets_at": LATER}}}}))
        with mock.patch("sys.stderr"):
            self.assertEqual([p["id"] for p in usage.look()], ["claude"])


if __name__ == "__main__":
    unittest.main()
