"""StillFrame: a preview may be destroyed while its still is being grabbed.
Since Qt 6.12 a pending grab belongs to the grabbed item, so that item has to
outlive the preview or the render thread uses a freed result. Runs the QML
components offscreen with qmltestrunner when Qt's test runner is installed;
CI's Ubuntu unit job has no Qt, so it skips there."""
import os
import pathlib
import shutil
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
THUMBS = ROOT / "components" / "thumbs"
TEST = ROOT / "tests" / "unit" / "qml" / "tst_still_frame.qml"


def runner():
    for candidate in ("qmltestrunner", "/usr/lib/qt6/bin/qmltestrunner"):
        found = shutil.which(candidate) if "/" not in candidate else candidate
        if found and os.path.exists(found):
            return found
    return ""


@unittest.skipUnless(runner(), "qmltestrunner is not installed")
class StillFrame(unittest.TestCase):
    def test_grab_outlives_its_frame(self):
        with tempfile.TemporaryDirectory(prefix="omadock-still-") as tmp:
            shutil.copytree(THUMBS, pathlib.Path(tmp) / "thumbs")
            shutil.copy(TEST, pathlib.Path(tmp) / TEST.name)
            env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
            result = subprocess.run(
                [runner(), "-input", str(pathlib.Path(tmp) / TEST.name)],
                capture_output=True, text=True, timeout=30, env=env)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            self.assertIn("Totals: 5 passed, 0 failed", output, output)


if __name__ == "__main__":
    unittest.main()
