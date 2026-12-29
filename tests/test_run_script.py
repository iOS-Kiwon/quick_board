"""Run with: python3 -m unittest discover -s tests -v

Flutter is replaced with a local stub; these tests never launch real devices.
"""

import json
import os
from pathlib import Path
import pty
import shutil
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
DEVICES = [
    {"id": "ios-simulator", "targetPlatform": "ios", "emulator": True},
    {"id": "iphone", "targetPlatform": "ios", "emulator": False},
    {"id": "android-phone", "targetPlatform": "android-arm64", "emulator": False},
]


class RunScriptTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="quick board run ")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.log = self.root / "flutter.jsonl"
        for name in ("run.sh", "demo.sh"):
            shutil.copy2(ROOT / name, self.root / name)
        for app in ("skulking", "yacht"):
            app_dir = self.root / "quick-board-flutter/apps" / app
            for platform in ("android", "ios", "web"):
                (app_dir / platform).mkdir(parents=True)
            (app_dir / "pubspec.yaml").touch()
        bin_dir = self.root / "bin"
        bin_dir.mkdir()
        flutter = bin_dir / "flutter"
        flutter.write_text(
            f"#!{sys.executable}\n"
            "import json, os, sys\n"
            "with open(os.environ['FAKE_FLUTTER_LOG'], 'a') as log:\n"
            "    log.write(json.dumps({'args': sys.argv[1:], 'cwd': os.getcwd()}) + '\\n')\n"
            "if sys.argv[1] == 'devices':\n"
            "    print(os.environ['FAKE_DEVICES'])\n"
            "    sys.exit(int(os.environ.get('FAKE_DISCOVERY_EXIT', '0')))\n"
            "sys.exit(int(os.environ.get('FAKE_RUN_EXIT', '0')))\n"
        )
        flutter.chmod(0o755)
        self.env = os.environ.copy()
        for name in ("APP", "MODE", "DEMO_DATA", "SHOW_ADMOB"):
            self.env.pop(name, None)
        self.env.update(
            PATH=f"{bin_dir}:{self.env['PATH']}",
            FAKE_FLUTTER_LOG=str(self.log),
            FAKE_DEVICES=json.dumps(DEVICES),
        )

    def run_script(self, *args, answers=None, script="run.sh", **env):
        command = ["/bin/bash", str(self.root / script), *args]
        options = dict(cwd=self.root, env={**self.env, **env}, stderr=subprocess.STDOUT)
        if answers is None:
            result = subprocess.run(
                command, input="", stdout=subprocess.PIPE, text=True, timeout=10, **options
            )
            return result.returncode, result.stdout
        master, slave = pty.openpty()
        try:
            process = subprocess.Popen(command, stdin=slave, stdout=subprocess.PIPE, **options)
            os.write(master, answers.encode())
            try:
                output, _ = process.communicate(timeout=10)
            except subprocess.TimeoutExpired:
                process.kill()
                process.communicate()
                self.fail("Interactive menu did not finish")
            return process.returncode, output.decode()
        finally:
            os.close(master)
            os.close(slave)

    def calls(self):
        return [json.loads(line) for line in self.log.read_text().splitlines()] if self.log.exists() else []

    def assert_run(self, device, demo=False, mode="debug", app="yacht", ads=False):
        calls = self.calls()
        runs = [call for call in calls if call["args"][0] == "run"]
        self.assertEqual(len(runs), 1)
        self.assertEqual(
            runs[0]["args"],
            ["run", f"--{mode}", f"--dart-define=SHOW_ADMOB={str(ads).lower()}",
             f"--dart-define=DEMO_DATA={str(demo).lower()}", "-d", device],
        )
        self.assertEqual(Path(runs[0]["cwd"]).name, app)

    def test_four_questions_select_ios_demo_and_prefer_physical_phone(self):
        code, output = self.run_script(answers="2\n2\n2\n2\n")
        self.assertEqual(code, 0, output)
        self.assertLess(output.index("[1/4]"), output.index("[2/4]"))
        self.assertLess(output.index("[2/4]"), output.index("[3/4]"))
        self.assertLess(output.index("[3/4]"), output.index("[4/4]"))
        self.assert_run("iphone", demo=True)
        self.assertEqual(len(self.calls()), 2)  # Discover once, then run.

    def test_web_development_needs_no_device_discovery(self):
        code, output = self.run_script(answers="2\n3\n1\n2\n")
        self.assertEqual(code, 0, output)
        self.assert_run("chrome")
        self.assertEqual(len(self.calls()), 1)

    def test_skulking_android_development(self):
        code, output = self.run_script(answers="1\n1\n1\n2\n")
        self.assertEqual(code, 0, output)
        self.assert_run("android-phone", app="skulking")

    def test_invalid_menu_answers_can_be_corrected(self):
        code, output = self.run_script(answers="x\n2\n0\n3\n9\n2\n2\n")
        self.assertEqual(code, 0, output)
        self.assert_run("chrome", demo=True)

    def test_end_of_input_cancels_without_running_flutter(self):
        code, output = self.run_script(answers="\x04")
        self.assertNotEqual(code, 0)
        self.assertIn("취소", output)
        self.assertEqual(self.calls(), [])

    def test_explicit_arguments_skip_questions(self):
        code, output = self.run_script("yacht", "web", "demo", answers="", SHOW_ADMOB="false")
        self.assertEqual(code, 0, output)
        self.assertNotIn("[1/4]", output)
        self.assertNotIn("[2/4]", output)
        self.assertNotIn("[3/4]", output)
        self.assertNotIn("[4/4]", output)
        self.assert_run("chrome", demo=True)

    def test_demo_shortcut_asks_platform_and_ads(self):
        code, output = self.run_script(script="demo.sh", answers="3\n2\n")
        self.assertEqual(code, 0, output)
        self.assertIn("[2/4]", output)
        self.assertIn("[4/4]", output)
        self.assertNotIn("[1/4]", output)
        self.assertNotIn("[3/4]", output)
        self.assert_run("chrome", demo=True)

    def test_existing_environment_options_and_device_id(self):
        code, output = self.run_script("iphone", APP="yacht", DEMO_DATA="true", MODE="release")
        self.assertEqual(code, 0, output)
        self.assert_run("iphone", demo=True, mode="release")

    def test_release_menu_runs_on_physical_phone_without_demo_data(self):
        code, output = self.run_script(answers="2\n2\n3\n2\n")
        self.assertEqual(code, 0, output)
        self.assert_run("iphone", mode="release")

    def test_explicit_release_overrides_debug_and_demo_environment(self):
        code, output = self.run_script(
            "yacht", "ios", "release", MODE="debug", DEMO_DATA="true"
        )
        self.assertEqual(code, 0, output)
        self.assert_run("iphone", mode="release")

    def test_release_menu_can_enable_ads(self):
        code, output = self.run_script(answers="2\n2\n3\n1\n")
        self.assertEqual(code, 0, output)
        self.assert_run("iphone", mode="release", ads=True)

    def test_development_menu_can_enable_ads(self):
        code, output = self.run_script(answers="1\n1\n1\n1\n")
        self.assertEqual(code, 0, output)
        self.assert_run("android-phone", app="skulking", ads=True)

    def test_ads_environment_skips_last_question(self):
        code, output = self.run_script(
            "yacht", "ios", "release", answers="", SHOW_ADMOB="true"
        )
        self.assertEqual(code, 0, output)
        self.assertNotIn("[4/4]", output)
        self.assert_run("iphone", mode="release", ads=True)

    def test_invalid_ads_answer_can_be_corrected(self):
        code, output = self.run_script("yacht", "ios", "release", answers="9\n1\n")
        self.assertEqual(code, 0, output)
        self.assertIn("1 또는 2를 입력하세요", output)
        self.assert_run("iphone", mode="release", ads=True)

    def test_end_of_input_at_ads_question_does_not_launch(self):
        code, output = self.run_script("yacht", "ios", "release", answers="\x04")
        self.assertNotEqual(code, 0)
        self.assertIn("취소", output)
        self.assertEqual(self.calls(), [])

    def test_demo_shortcut_can_enable_ads(self):
        code, output = self.run_script("ios", script="demo.sh", answers="1\n")
        self.assertEqual(code, 0, output)
        self.assert_run("iphone", demo=True, ads=True)

    def test_web_release(self):
        code, output = self.run_script("yacht", "web", "release")
        self.assertEqual(code, 0, output)
        self.assert_run("chrome", mode="release")

    def test_skulking_release_menu(self):
        code, output = self.run_script(answers="1\n1\n3\n2\n")
        self.assertEqual(code, 0, output)
        self.assert_run("android-phone", app="skulking", mode="release")

    def test_release_selection_is_rejected_on_simulator(self):
        code, output = self.run_script(
            "yacht", "ios", "release", FAKE_DEVICES=json.dumps(DEVICES[:1])
        )
        self.assertNotEqual(code, 0)
        self.assertIn("MODE=debug ./run.sh yacht ios dev", output)
        self.assertEqual(len(self.calls()), 1)

    def test_no_phone_reports_error_without_launching(self):
        code, output = self.run_script("yacht", "ios", "dev", FAKE_DEVICES="[]")
        self.assertNotEqual(code, 0)
        self.assertIn("ios 기기를 찾을 수 없습니다", output)
        self.assertEqual(len(self.calls()), 1)

    def test_device_discovery_failure_is_reported(self):
        code, output = self.run_script("yacht", "ios", "dev", FAKE_DISCOVERY_EXIT="9")
        self.assertNotEqual(code, 0)
        self.assertIn("기기 목록을 가져오지 못했습니다", output)
        self.assertEqual(len(self.calls()), 1)

    def test_explicit_release_is_rejected_on_simulator(self):
        code, output = self.run_script(
            "yacht", "ios", "dev", MODE="release", FAKE_DEVICES=json.dumps(DEVICES[:1])
        )
        self.assertNotEqual(code, 0)
        self.assertIn("시뮬레이터/에뮬레이터", output)
        self.assertEqual(len(self.calls()), 1)

    def test_default_debug_runs_on_simulator(self):
        code, output = self.run_script(
            "yacht", "ios", "dev", FAKE_DEVICES=json.dumps(DEVICES[:1])
        )
        self.assertEqual(code, 0, output)
        self.assert_run("ios-simulator")

    def test_flutter_failure_reaches_caller(self):
        code, _ = self.run_script("yacht", "web", "dev", FAKE_RUN_EXIT="7")
        self.assertEqual(code, 7)

    def test_unavailable_skulking_demo_is_rejected(self):
        code, output = self.run_script("skulking", "web", "demo")
        self.assertNotEqual(code, 0)
        self.assertIn("요트다이스만 지원", output)
        self.assertEqual(self.calls(), [])
