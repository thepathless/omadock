#!/usr/bin/env python3
"""The hover callout must never take a click from the icon it names.

The macOS look's name chip lives in its own popup surface (TooltipWindow) that
floats above the magnified artwork. Popup surfaces are input surfaces unless
told otherwise: the window carries `mask: Region {}` - an empty input region -
so a press anywhere on the chip passes through to the dock, and a click on the
icon's drawn top edge (painted above the card, under the chip) still reaches
the tile's MouseArea.

That property is invisible in the QML unless someone checks for it, and losing
it does not throw: the click is simply swallowed by an empty tooltip. This pins
the empty mask and the two anchoring values that keep the window's own box off
the artwork: the target is the icon box, and the gap is DockLabel.macGap, which
reads the same artBox as the click area (tests/unit/test_art_hitbox.py).

Measured live on a headless output with the callout open (name progress 1.0):
clicks on the art's top edge launched the app, and a click on the callout
itself at 10px above the art opened nothing and left both the wave and the chip
up (tests/live/click-edge.sh).
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
WINDOW = ROOT / "components" / "TooltipWindow.qml"
LABEL = ROOT / "components" / "DockLabel.qml"
SUITE = ROOT / "tests" / "live" / "click-edge.sh"


class TooltipInput(unittest.TestCase):
    def test_the_callout_takes_no_input(self):
        text = WINDOW.read_text(encoding="utf-8")
        self.assertRegex(
            text, r"(?m)^  mask: Region \{\}$",
            "the tooltip window must keep an empty input region, or it swallows "
            "clicks meant for the dock under it")

    def test_the_callout_gap_comes_from_the_art(self):
        label = LABEL.read_text(encoding="utf-8")
        self.assertIn("gap: label.macChip ? label.macGap : label.chipGap", label,
                      "the callout must clear the drawn artwork, not sit at slot height")
        self.assertIn("target: label.iconBox ? label.iconBox : label.parent", label,
                      "the callout is anchored to the same box the art is drawn in")

    def test_the_click_suite_clicks_under_an_open_callout(self):
        suite = SUITE.read_text(encoding="utf-8")
        self.assertNotIn('conf["showTooltips"] = False', suite,
                         "the click gate must not switch the callout off: it has to pass "
                         "through it")
        self.assertIn('"name"', suite, "the suite waits for the callout")
        self.assertIn("progress", suite, "the callout's own progress is the condition")


if __name__ == "__main__":
    unittest.main()
