#!/usr/bin/env python3
"""Test actual signing/publish entrypoints without any GitHub writes."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
TAG = "v1.2.3-vc123"
GOOD = "البحث في الألبومات بقى أسرع، والنتايج بتظهر أول ما تكتب."
BAD = ("", "  \n", "# v1.2.3-vc123", "release v1.2.3-vc123", "debug build",
       "نسخة للتصوير بس", "# Screenshots\n![صورة](screen.png)", "تحسينات عامة",
       "إصلاح بعض الأخطاء", "Update: fixes and improvements")


class ChangelogGateTest(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)
        self.registry = self.root / "registry.json"
        self.registry.write_text('{"changelog_required":true}', encoding="utf-8")
        self.body = self.root / "notes.md"

    def guard(self, *args):
        return subprocess.run(["python3", str(HERE / "signing_guard.py"), "--registry",
                               str(self.registry), "--tag", TAG, *args],
                              text=True, capture_output=True)

    def test_notes_file(self):
        for body in (*BAD, GOOD):
            with self.subTest(body=body):
                self.body.write_text(body, encoding="utf-8")
                r = self.guard("--changelog-only", "--release-body-file", str(self.body))
                self.assertEqual(r.returncode, 0 if body == GOOD else 1, r.stderr)

    def test_release_json_uses_actual_body(self):
        for tag, body, expected in [(TAG, "", 1), (TAG, None, 1), (TAG, 42, 1),
                                    (TAG, GOOD, 0), ("v2.0.0", GOOD, 1)]:
            with self.subTest(tag=tag, body=body):
                self.body.write_text(json.dumps({"tagName": tag, "body": body, "title": GOOD}),
                                     encoding="utf-8")
                r = self.guard("--changelog-only", "--release-json", str(self.body))
                self.assertEqual(r.returncode, expected, r.stderr)
        self.body.write_text("not JSON", encoding="utf-8")
        self.assertEqual(self.guard("--changelog-only", "--release-json", str(self.body)).returncode, 1)

    def test_feed_arabic_is_mandatory(self):
        for body, name, expected in [("", "1.2.3", 1), (GOOD, "1.2.3", 0),
                                     (GOOD, "2.0.0", 1)]:
            self.body.write_text(json.dumps({"versionName": name, "versionCode": 123,
                                            "notesAr": body, "notesEn": "English notes"}),
                                 encoding="utf-8")
            r = self.guard("--changelog-only", "--feed-json", str(self.body))
            self.assertEqual(r.returncode, expected, r.stderr)

    def test_proof_path_also_refuses_blank_notes(self):
        self.body.write_text("", encoding="utf-8")
        r = self.guard("--require-proof", "--apk", "does-not-exist.apk",
                       "--release-body-file", str(self.body))
        self.assertEqual(r.returncode, 1)
        self.assertIn("مفيش وصف تغيير", r.stderr)
        self.assertNotIn("Traceback", r.stderr)

    def test_publish_stops_before_touching_github(self):
        apk = self.root / "fake.apk"
        apk.touch()
        fake_gh = self.root / "gh"
        fake_gh.write_text('#!/bin/sh\necho "UNEXPECTED GH CALL" >&2\nexit 77\n', encoding="utf-8")
        fake_curl = self.root / "curl"
        fake_curl.write_text('#!/bin/sh\ncp "$TEST_REGISTRY" "$4"\n', encoding="utf-8")
        for exe in (fake_gh, fake_curl):
            exe.chmod(0o755)
        env = dict(os.environ, PATH=f"{self.root}:{os.environ['PATH']}",
                   TEST_REGISTRY=str(self.registry), RELEASE_NOTES_FILE=str(self.body))
        for body in (*BAD, GOOD):
            with self.subTest(body=body):
                self.body.write_text(body, encoding="utf-8")
                r = subprocess.run(["bash", str(HERE / "publish_apk.sh"), str(apk), TAG,
                                    "owner/repo"], cwd=self.root, env=env,
                                   text=True, capture_output=True)
                self.assertNotEqual(r.returncode, 0)  # no real APK or network
                self.assertNotIn("UNEXPECTED GH CALL", r.stderr)
                if body == GOOD:
                    self.assertIn("changelog: OK", r.stdout)
                    self.assertIn("فحص التوقيع", r.stdout)
                else:
                    self.assertIn("ارفض", r.stderr)
                    self.assertNotIn("فحص التوقيع", r.stdout)


if __name__ == "__main__":
    unittest.main()
