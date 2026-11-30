"""The wave's pointer reading must be taken in the window's frame, and cushioned.

`DockStyleLogic.wavePointer` places the pointer in the row's unmagnified frame,
the frame the home centres are measured in. The card grows around its centre as
slots magnify, so a fixed pointer reads further right in the *card* the larger
the wave makes it - enough to put the peak a slot off the tile under the
cursor. Compensating from the card's own geometry closes a loop:

    pointer -> magnify -> slot widths -> card width -> card x -> pointer

and `DockLabels.anchoredX` rounds the card's x to a whole pixel while its width
moves continuously, so the loop has no fixed point. Measured on the live dock:
with the pointer resting at a section boundary (the steepest slope) every item's
x toggled by 1px in 21/40 samples; undamped, the dock redrew every frame and
pegged a core (240 jiffies/2.4s against 28 with the hover effect off).

The pointer's position in the window is what the compositor delivered, and no
dock geometry can change it, so the fix reads `point.scenePosition.x` and
subtracts constants. STYLE_LOGIC / DOCK override the files (to check that the
test can fail).
"""
import os
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
STYLE_LOGIC = pathlib.Path(os.environ.get("STYLE_LOGIC", ROOT / "components/logic/DockStyleLogic.qml"))
DOCK = pathlib.Path(os.environ.get("DOCK", ROOT / "Dock.qml"))
# The pointer the tiles read: the follower's value, wired to the card's handler.
FOLLOWER = pathlib.Path(os.environ.get("FOLLOWER", ROOT / "components/DockWaveFollower.qml"))
MOTION = pathlib.Path(os.environ.get("MOTION", ROOT / "DockMotion.js"))

FUNC = re.compile(r"^  function wavePointer\((.*?)\) \{\n(.*?)^  \}", re.S | re.M)
POINTER = re.compile(r"readonly property real pointerX: (.*)")
WIRE = re.compile(r"DockWaveFollower \{ ([^\n]*)\}")
TARGET = re.compile(r"readonly property real target: follower\.tracking\n\s*\? (.*)")
WRAPPER = re.compile(r"^  function wavePointerAt\((.*?)\) \{ return styleLogic\.wavePointer\((.*?)\) \}$", re.M)
# Reading the pointer in the card's own frame: the quantity the fix removed.
LOCAL_READ = re.compile(r"cardHover\.point\.position\.x|cardX \+")


def wave_pointer_body(text):
    m = FUNC.search(text)
    return m.group(2) if m else ""


def pointer_binding(text):
    m = POINTER.search(text)
    return m.group(1).strip() if m else ""


def wiring(text):
    m = WIRE.search(text)
    return m.group(1) if m else ""


def cushion(text):
    m = TARGET.search(text)
    return m.group(1).strip() if m else ""


def reading(scene_x, rest_left, row_offset):
    """The row-frame position of a pointer delivered at scene_x."""
    return scene_x - rest_left - row_offset


class WaveFrame(unittest.TestCase):
    def test_star_logic(self):
        body = wave_pointer_body(STYLE_LOGIC.read_text(encoding="utf-8"))
        self.assertTrue(body, "wavePointer not found in DockStyleLogic.qml")
        self.assertIsNone(LOCAL_READ.search(body),
                          "wavePointer adds the card's own position to the pointer; "
                          "that closes the pointer -> magnify -> width -> x -> pointer loop")
        self.assertIn("sceneX", body, "wavePointer must take the pointer in the window's frame")
        self.assertIn("anchoredX", body, "wavePointer must measure the card where it rests")

    def test_dock_passes_the_window_position(self):
        dock = DOCK.read_text(encoding="utf-8")
        self.assertEqual(pointer_binding(dock), "waveFollower.value",
                         "pointerX must be the cushioned pointer the follower settles on")
        self.assertIn("hover: cardHover", wiring(dock),
                      "the follower must read the card's own handler")
        m = WRAPPER.search(dock)
        self.assertTrue(m, "Dock.qml must delegate the frame reading to wavePointer")
        self.assertIn("dockCardComp.rowOffset", m.group(2),
                      "the row offset is part of the frame wavePointer measures in")

    def test_the_pointer_is_cushioned_per_event(self):
        """The cushion must ride the pointer's own update cadence. A Behavior
        restarts per event (measured 30-33% late frames) and a FrameAnimation
        ticks every frame (21-49% late); the decay steps on each event and
        hands the last few pixels to one settle ease."""
        text = FOLLOWER.read_text(encoding="utf-8")
        code = "\n".join(line.split("//")[0] for line in text.splitlines())
        self.assertNotIn("Behavior on", code, "no per-event easing on the pointer")
        self.assertNotIn("FrameAnimation", code,
                         "a frame-driven follow doubles the draws per vsync and drops frames")
        self.assertIn("Date.now()", code, "the decay must be in time, not in events")
        self.assertEqual(cushion(text), "follower.root.wavePointerAt(follower.hover.point.scenePosition.x) : -1e6",
                         "the follower reads the pointer's scene position")
        self.assertIn("follower.lastAt = 0", code,
                      "entering the dock starts from the pointer, not from far away")
        self.assertIn("interval: 45", code,
                      "one debounce hands the residual lag to the settle ease")
        self.assertIn("settle.stop()", code, "a new event cancels the settle ease")
        plan = MOTION.read_text(encoding="utf-8")
        self.assertRegex(plan, r"follow: full \? \d+ : on \? \d+ : 0",
                         "DockMotion owns the cushion's time constant, 0 with animations off")

    def test_touching_the_dock_grows_the_row(self):
        """The macOS dock does not snap its icons to full size the instant the
        pointer arrives; it grows them, over about a sixth of a second. One ease
        per arrival and per departure - never per pointer event, which is what
        would re-run it on every motion (see the cushion above)."""
        follower = FOLLOWER.read_text(encoding="utf-8")
        style = STYLE_LOGIC.read_text(encoding="utf-8")
        dock = DOCK.read_text(encoding="utf-8")
        self.assertIn("property real presence: 0", follower)
        self.assertIn("function easePresence(to)", follower)
        self.assertIn("follower.easePresence(1)", follower, "arriving starts the grow")
        self.assertIn("follower.easePresence(0)", follower, "leaving eases it back")
        self.assertIn('arrival.duration = follower.motion.level === "reduced" ? 90 : 170', follower)
        # Off the dock the last reading is kept: the departure shrink needs it.
        self.assertIn("if (!follower.tracking) return", follower)
        self.assertNotIn("else follower.snap()", follower,
                         "snapping the pointer away on leave would skip the departure ease")
        self.assertIn("var grow = root.wavePresence", style)
        self.assertIn("return grow * Math.pow", style)
        self.assertIn("readonly property real wavePresence: waveFollower.presence", dock)

    def test_the_wave_does_not_ease_the_pointer(self):
        """Each tile's magnifier Behavior must stand down while the wave drives
        it. A retargeted 110ms ease never reaches a target that moves on every
        event: the row trails the cursor, and the retargeting itself re-runs
        the animation on each event (measured: 36 fps and 43% of frames late
        against 58 fps and 1% with the Behavior disabled)."""
        behaviors = 0
        for path in sorted((ROOT / "components").glob("*.qml")):
            text = path.read_text(encoding="utf-8")
            # Only the tiles the wave drives (they read magnifyScaleAt); a
            # window preview's own hover zoom is not part of the row.
            if "magnifyScaleAt" not in text:
                continue
            for m in re.finditer(r"Behavior on magnifyScale \{\n((?:    .*\n)*?)  \}", text):
                body = m.group(1)
                if "NumberAnimation" not in body:
                    continue
                behaviors += 1
                self.assertIn("waveHover", body, f"{path.name}: the magnifier ease runs in wave mode")
                self.assertIn("hover > 0", body, f"{path.name}: the ease must stand down with animations off")
        self.assertGreaterEqual(behaviors, 5, "the row's tiles own the magnifier ease")

    def test_the_loop_in_numbers(self):
        """A centred card at a fixed pointer: a reading taken in the card walks
        a pixel as the width creeps, the window reading does not. W=1920, rest
        card 760, resting left (1920-760)/2 = 580, pointer at 900."""
        rest, scene_x = 760.0, 900.0
        rest_left = round((1920 - rest) / 2)
        olds, news = [], []
        for step in range(0, 200):
            width = rest + 0.02 * step              # the wave grows the card smoothly
            card_left = round((1920 - width) / 2)   # ... drawn on a whole pixel
            olds.append(width - card_left - (width - rest) / 2)  # pointer in the card
            news.append(reading(scene_x, rest_left, 0))
        self.assertEqual(len(set(news)), 1, "the window reading must be constant")
        self.assertGreaterEqual(max(olds) - min(olds), 1.0,
                                "the card reading must show the pixel walk this pins")


if __name__ == "__main__":
    unittest.main()
