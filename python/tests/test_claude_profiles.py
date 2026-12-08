"""Tests for the Python library. Uses a fake Claude.app in a temp folder with
test mode on, so nothing real is opened, quit or changed.

    python3 -m unittest discover -s python/tests
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "python"))

import claude_profiles as cp  # noqa: E402


class ClaudeProfilesTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.claude = self.tmp / "Claude.app"
        subprocess.run(["bash", str(ROOT / "tests" / "fake-claude.sh"), str(self.claude)], check=True)
        (self.tmp / "Applications").mkdir()
        (self.tmp / "Support").mkdir()
        self.ps = self.tmp / "ps.txt"
        self.ps.write_text("")
        self.open_log = self.tmp / "open.log"
        self.env = {
            "CLAUDE_PROFILES_TEST_MODE": "1",
            "CLAUDE_PROFILES_CLAUDE_APP": str(self.claude),
            "CLAUDE_PROFILES_APPS_DIR": str(self.tmp / "Applications"),
            "CLAUDE_PROFILES_SUPPORT_DIR": str(self.tmp / "Support"),
            "CLAUDE_PROFILES_TRASH_DIR": str(self.tmp / "Trash"),
            "CLAUDE_PROFILES_SCAN_DIRS": str(self.tmp / "Applications"),
            "CLAUDE_PROFILES_BUNDLE_ID": "test.claude-profiles.fake-claude",
            "CLAUDE_PROFILES_TEST_LINK_HANDLER": str(self.claude),
            "CLAUDE_PROFILES_TEST_PS": str(self.ps),
            "CLAUDE_PROFILES_TEST_OPEN_LOG": str(self.open_log),
        }
        self.saved = {k: os.environ.get(k) for k in self.env}
        os.environ.update(self.env)

    def tearDown(self):
        for k, v in self.saved.items():
            if v is None:
                os.environ.pop(k, None)
            else:
                os.environ[k] = v
        shutil.rmtree(self.tmp, ignore_errors=True)

    def config(self, profile_dir, **values):
        path = self.tmp / "Support" / profile_dir
        path.mkdir(exist_ok=True)
        (path / "config.json").write_text(json.dumps(values))

    def test_version_matches_package(self):
        self.assertEqual(cp.version(), cp.__version__)

    def test_create_list_and_theme(self):
        p = cp.create("Work", theme="light")
        self.assertEqual((p.name, p.theme, p.open, p.account), ("Work", "light", False, None))
        self.assertTrue(Path(p.app).is_dir())
        self.assertEqual([x.name for x in cp.list_profiles()], ["default", "Work"])
        self.assertEqual(cp.set_theme("work", "dark").theme, "dark")
        self.assertEqual(cp.get_profile("WORK").theme, "dark")
        self.assertIsNone(cp.get_profile("nope"))

    def test_errors_carry_message_and_code(self):
        with self.assertRaises(cp.ClaudeProfilesError) as e:
            cp.create("bad name")
        self.assertEqual(e.exception.exit_code, 2)
        self.assertIn("letters, digits", str(e.exception))
        cp.create("Work")
        with self.assertRaises(cp.ClaudeProfilesError) as e:
            cp.create("Work")
        self.assertEqual(e.exception.exit_code, 1)
        self.assertIn("already exists", str(e.exception))

    def test_open_state_and_shared_accounts(self):
        p = cp.create("Work")
        self.ps.write_text(f" 222 {self.claude}/Contents/MacOS/Claude --user-data-dir={p.data_dir}\n")
        self.assertEqual(cp.get_profile("Work").pid, 222)
        self.config("Claude", lastKnownAccountUuid="same")
        self.config("Claude-Work", lastKnownAccountUuid="same")
        self.assertEqual(cp.shared_accounts(), [("default", "Work")])

    def test_doctor_finds_and_fixes_copies(self):
        self.assertTrue(cp.doctor().ok)
        copy = self.tmp / "Applications" / "Claude 2.app"
        subprocess.run(["bash", str(ROOT / "tests" / "fake-claude.sh"), str(copy)], check=True)
        report = cp.doctor()
        self.assertFalse(report.ok)
        self.assertEqual([c.id for c in report.failed()], ["stray-copies"])
        self.assertEqual(report.failed()[0].details["paths"], [str(copy)])
        fixed = cp.doctor(fix=True)
        self.assertTrue(fixed.ok)
        self.assertFalse(copy.exists())

    def test_login_quits_others_and_reports(self):
        cp.create("Work")
        self.config("Claude-Work", lastKnownAccountUuid="old")
        self.ps.write_text(f" 111 {self.claude}/Contents/MacOS/Claude\n")
        with self.assertRaises(cp.ClaudeProfilesError) as e:
            cp.login("Work", timeout=0, echo=False)
        self.assertIn("quit them first", str(e.exception))
        r = cp.login("Work", quit_others=True, timeout=0, echo=False)
        self.assertEqual((r.signed_in, r.account, r.reopened), (False, "old", ["default"]))
        self.assertEqual(self.open_log.read_text().split(), ["Work", "default"])

    def test_remove(self):
        cp.create("Work")
        r = cp.remove("Work", data=True)
        self.assertTrue(r.data_removed)
        self.assertEqual([x.name for x in cp.list_profiles()], ["default"])
        self.assertTrue((self.tmp / "Trash" / "Claude Work.app").is_dir())


if __name__ == "__main__":
    unittest.main()
