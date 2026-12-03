"""LocalAppLibrary refreshes its icon index when desktop entries change.

Runs the real LocalAppLibrary component offscreen in Quickshell against an
isolated HOME/XDG_DATA_DIRS fixture, verifying:
  1. Relocating or installing an app while the shell runs (e.g. system -> user
     Flatpak) updates iconIndex live via the debounced rescan.
  2. Re-running the index check when no icon directories changed hits the
     cache and does not emit a redundant appsChanged() rebuild.
"""
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[2]
QS = shutil.which("qs")


def write_desktop(path, name, icon):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(
        f"[Desktop Entry]\nType=Application\nName={name}\nIcon={icon}\nExec=true\n"
    )


def write_svg(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"/>')


@unittest.skipUnless(QS, "requires Quickshell")
class LocalAppLibraryIcons(unittest.TestCase):
    def test_relocated_app_updates_icon_index_and_unchanged_cache_hit_is_quiet(self):
        with tempfile.TemporaryDirectory(prefix="omadock-local-lib-") as tmp:
            tmp = Path(tmp)
            home = tmp / "home"
            home.mkdir()
            sys_share = tmp / "sys-flatpak"
            user_share = home / ".local/share/flatpak/exports/share"
            (user_share / "applications").mkdir(parents=True)
            (user_share / "icons/hicolor/scalable/apps").mkdir(parents=True)

            app_id = "org.example.Widget"
            sys_desktop = sys_share / "applications" / f"{app_id}.desktop"
            sys_svg = sys_share / "icons/hicolor/scalable/apps" / f"{app_id}.svg"
            write_desktop(sys_desktop, "Widget", app_id)
            write_svg(sys_svg)

            commons = tmp / "Commons"
            commons.mkdir()
            (commons / "qmldir").write_text("singleton Util 1.0 Util.qml\n")
            (commons / "Util.qml").write_text(
                'pragma Singleton\nimport QtQuick\nQtObject {\n'
                '  function fileUrl(p) { return "file://" + p }\n'
                '}\n'
            )

            components_uri = json.dumps((ROOT / "components").as_uri())
            (tmp / "shell.qml").write_text(
                f"""import QtQuick
import Quickshell
import Quickshell.Io
import {components_uri} as Components

ShellRoot {{
  id: shellRoot
  property int appsSignalCount: 0
  QtObject {{
    id: hostStub
    property var appLibrary: lib
    property var themeIconsFileRef: null
    property var appRows: []
  }}
  Components.LocalAppLibrary {{
    id: lib
    rootRef: hostStub
    onAppsChanged: shellRoot.appsSignalCount++
  }}
  IpcHandler {{
    target: "local-lib-test"
    function icon(name: string): string {{ return lib.iconSource(name) }}
    function signals(): int {{ return shellRoot.appsSignalCount }}
    function refresh(): void {{ lib.refreshIcons() }}
  }}
}}
"""
            )

            env = dict(
                os.environ,
                HOME=str(home),
                XDG_CACHE_HOME=str(home / ".cache"),
                XDG_STATE_HOME=str(home / ".local/state"),
                XDG_DATA_DIRS=f"{user_share}:{sys_share}",
                QT_QPA_PLATFORM="offscreen",
                QT_QPA_PLATFORMTHEME="",
                QT_QUICK_CONTROLS_STYLE="Basic",
            )
            env.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
            env.pop("QS_DISABLE_FILE_WATCHER", None)

            with (tmp / "shell.log").open("w") as log:
                proc = subprocess.Popen(
                    [QS, "-p", str(tmp)],
                    env=env,
                    stdout=log,
                    stderr=subprocess.STDOUT,
                    start_new_session=True,
                )
                try:
                    def call(*args):
                        return subprocess.run(
                            [QS, "-p", str(tmp), "ipc", "call", "local-lib-test", *args],
                            env=env,
                            text=True,
                            capture_output=True,
                            timeout=5,
                        )

                    def wait(predicate, timeout=8):
                        until = time.monotonic() + timeout
                        while time.monotonic() < until:
                            if predicate():
                                return
                            if proc.poll() is not None:
                                break
                            time.sleep(0.05)
                        self.fail("condition failed:\n" + (tmp / "shell.log").read_text())

                    # 1. Initial scan resolves the system icon.
                    wait(lambda: call("icon", app_id).stdout.strip() == f"file://{sys_svg}")
                    initial_signals = int(call("signals").stdout.strip())

                    # 2. Simulate uninstalling system Flatpak and installing user Flatpak
                    #    while Quickshell is running. Sleep past filesystem mtime step.
                    time.sleep(0.05)
                    sys_svg.unlink()
                    sys_desktop.unlink()
                    user_desktop = user_share / "applications" / f"{app_id}.desktop"
                    user_svg = user_share / "icons/hicolor/scalable/apps" / f"{app_id}.svg"
                    write_svg(user_svg)
                    write_desktop(user_desktop, "Widget", app_id)

                    wait(
                        lambda: call("icon", app_id).stdout.strip() == f"file://{user_svg}",
                        timeout=10,
                    )
                    # Wait for any trailing DesktopEntries.applicationsChanged burst
                    # + the 750ms debounce to finish before asserting the steady-state
                    # cached refresh does not emit another appsChanged().
                    last_sig = int(call("signals").stdout.strip())
                    stable_since = time.monotonic()
                    while time.monotonic() - stable_since < 1.2:
                        time.sleep(0.2)
                        cur_sig = int(call("signals").stdout.strip())
                        if cur_sig != last_sig:
                            last_sig = cur_sig
                            stable_since = time.monotonic()
                    after_relocate_signals = last_sig
                    self.assertGreater(after_relocate_signals, initial_signals)

                    # 3. A subsequent refresh with no disk changes hits the cache and
                    #    must not emit a redundant appsChanged().
                    call("refresh")
                    time.sleep(0.8)
                    self.assertEqual(
                        int(call("signals").stdout.strip()),
                        after_relocate_signals,
                    )
                    self.assertNotRegex(
                        (tmp / "shell.log").read_text(),
                        r"TypeError|ReferenceError|is not a function",
                    )
                finally:
                    if proc.poll() is None:
                        os.killpg(proc.pid, signal.SIGTERM)
                        proc.wait(timeout=5)


if __name__ == "__main__":
    unittest.main()
