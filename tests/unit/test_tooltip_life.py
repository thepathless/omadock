"""TooltipLife handoff: reclaiming a tooltip before the previous yield's
release timer fires must still hide the other tooltip (A->B->A), and leaving
the dock alone keeps the hold/fade. Runs the QML component offscreen with
qmltestrunner when Qt's test runner is installed; CI's Ubuntu unit job has no
Qt, so it skips there."""
import os
import pathlib
import shutil
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
COMPONENT = ROOT / "components" / "TooltipLife.qml"
TEST = ROOT / "tests" / "unit" / "qml" / "tst_tooltip_life.qml"


def runner():
    for candidate in ("qmltestrunner", "/usr/lib/qt6/bin/qmltestrunner"):
        found = shutil.which(candidate) if "/" not in candidate else candidate
        if found and os.path.exists(found):
            return found
    return ""


@unittest.skipUnless(runner(), "qmltestrunner is not installed")
class TooltipLife(unittest.TestCase):
    def test_handoff_and_reclaim(self):
        with tempfile.TemporaryDirectory(prefix="omadock-tooltip-") as tmp:
            shutil.copy(COMPONENT, pathlib.Path(tmp) / "TooltipLife.qml")
            shutil.copy(TEST, pathlib.Path(tmp) / TEST.name)
            env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
            result = subprocess.run(
                [runner(), "-input", str(pathlib.Path(tmp) / TEST.name)],
                capture_output=True, text=True, timeout=30, env=env)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            self.assertIn("Totals: 4 passed, 0 failed", output, output)


if __name__ == "__main__":
    unittest.main()
