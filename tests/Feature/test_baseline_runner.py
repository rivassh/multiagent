import json
import os
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]


class TestSuiteBaselineTest(unittest.TestCase):
    def test_unified_runner_exists_and_is_executable(self):
        runner = ROOT / "scripts" / "run_tests.sh"
        self.assertTrue(runner.exists(), "scripts/run_tests.sh must exist")
        self.assertTrue(os.access(runner, os.X_OK), "scripts/run_tests.sh must be executable")

    def test_package_has_test_script(self):
        pkg = json.loads((ROOT / "package.json").read_text(encoding="utf-8"))
        self.assertIn("test", pkg.get("scripts", {}), "package.json must define a test script")

    def test_github_ci_covers_coordination_branch(self):
        ci = (ROOT / ".github" / "workflows" / "protocol.yml").read_text(encoding="utf-8")
        self.assertIn("master", ci, "GitHub CI must trigger on the master coordination branch")

    def test_gitea_ci_covers_coordination_branch(self):
        ci = (ROOT / ".gitea" / "workflows" / "protocol.yml").read_text(encoding="utf-8")
        self.assertIn("master", ci, "Gitea CI must trigger on the master coordination branch")

    def test_baseline_report_present(self):
        report = ROOT / "reports" / "test_baseline.md"
        self.assertTrue(report.exists(), "reports/test_baseline.md must document the baseline")

    def test_integration_script_is_portable(self):
        script = ROOT / "tests" / "Integration" / "zero_phase_roadmap_synthesis_test.py"
        self.assertTrue(script.exists(), "integration script must exist")
        contents = script.read_text(encoding="utf-8")
        self.assertNotIn("/opt/multiagent", contents,
                         "integration script must not hardcode the container-only /opt/multiagent path")


if __name__ == "__main__":
    unittest.main()