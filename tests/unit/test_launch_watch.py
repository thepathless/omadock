"""scripts/launch-watch.py: GIO's Launched signal, as busctl prints it, becomes
the desktop id of the entry that was launched."""
import importlib.util
import io
import json
import pathlib
import unittest

SCRIPTS = pathlib.Path(__file__).resolve().parents[2] / "scripts"
spec = importlib.util.spec_from_file_location("launch_watch", SCRIPTS / "launch-watch.py")
launch_watch = importlib.util.module_from_spec(spec)
spec.loader.exec_module(launch_watch)


def message(path, member="Launched", data=None, **extra):
    """A Launched signal the way `busctl monitor --json=short` prints it."""
    if data is None:
        data = list(path.encode()) + [0]
    return json.dumps({"type": "signal", "member": member, **extra,
                       "payload": {"type": "aysxasa{sv}", "data": [data, "", 1234, [], {}]}})


def ids(lines):
    """The desktop ids the watcher prints for busctl lines (decoded, so the
    JSON's spacing is not part of the contract)."""
    return [json.loads(out) for out in launch_watch.lines_out(lines)]


class LaunchWatch(unittest.TestCase):
    def test_launch_gives_its_desktop_id(self):
        self.assertEqual(ids([message("/usr/share/applications/org.gnome.Nautilus.desktop")]),
                         [{"id": "org.gnome.Nautilus"}])

    def test_subdirectory_ids_follow_the_xdg_rule(self):
        self.assertEqual(ids([message("/home/u/.local/share/applications/kde/konsole.desktop")]),
                         [{"id": "kde-konsole"}])

    def test_anything_else_is_skipped(self):
        lines = ["not json", "[]", message("/usr/share/applications/x.desktop", member="Other"),
                 message("/tmp/not-an-entry.txt"), json.dumps({"member": "Launched", "payload": {}})]
        self.assertEqual(ids(lines), [])

    def test_a_path_is_taken_whole_or_not_at_all(self):
        # Each would read as /usr/share/applications/foot.desktop if the bad
        # values were dropped: an out-of-range value, a NUL inside, a bool;
        # or if a terminator that only equals 0 were taken for the NUL.
        path = list(b"/usr/share/applications/foot.desktop")
        for data in (path[:5] + [300] + path[5:] + [0], path[:5] + [0] + path[5:] + [0],
                     path[:5] + [True] + path[5:], path + [False], path + [0.0]):
            self.assertEqual(ids([message("", data=data)]), [])
        # Bytes that are not UTF-8.
        self.assertEqual(ids([message("", data=list(b"/usr/share/applications/f\xffoot.desktop"))]), [])
        # Without the trailing NUL it is still the same path.
        self.assertEqual(ids([message("", data=path)]), [{"id": "foot"}])

    def test_a_line_longer_than_the_bound_is_dropped_whole(self):
        launch = message("/usr/share/applications/foot.desktop")
        # A launch at the end of an overlong line is part of that line: read
        # in pieces, its tail alone would parse as a launch.
        huge = "x" * (launch_watch.MAX_LINE + 1) + launch
        stream = io.BytesIO("\n".join([huge, launch, huge]).encode() + b"\n" + launch.encode())
        self.assertEqual(ids(launch_watch.bounded_lines(stream)), [{"id": "foot"}, {"id": "foot"}])


if __name__ == "__main__":
    unittest.main()
