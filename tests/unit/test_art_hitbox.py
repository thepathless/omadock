#!/usr/bin/env python3
"""A click on the visible top of a magnified icon must open the app.

The wave draws a tile's artwork upward from the slot floor, so at the macOS
look's 1.6 peak roughly 18px of icon is painted above the slot. The tile's
MouseArea used to stop at the slot edge, so that strip was decoration: the
click landed in the card's padding and nothing happened. This pins the three
pieces that make the drawn art clickable - one shared geometry rule, every
wave-driven tile extending its click area with it, and a window input mask
that reaches as high as the art is drawn.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
STYLE_LOGIC = ROOT / "components" / "logic" / "DockStyleLogic.qml"
CARD = ROOT / "components" / "DockCard.qml"
DOCK = ROOT / "Dock.qml"

# Every tile the wave scales: file -> the id it reads its own geometry from.
TILES = {
    "DockItem.qml": "item",
    "DockAppGroupItem.qml": "gitem",
    "DockFolderItem.qml": "fitem",
    "DockIconButton.qml": "btn",
    "DockDriveItem.qml": "ditem",
}

FORMULA = re.compile(
    r"function artOverhang\(root, scale, slotHeight\) \{\n\s*return (.*)\n\s*\}")


def overhang(base_icon_art, scale, slot_height, art_bottom):
    body = FORMULA.search(STYLE_LOGIC.read_text(encoding="utf-8"))
    assert body, "DockStyleLogic.artOverhang not found"
    expr = body.group(1)
    for name, value in (("root.baseIconArt", base_icon_art), ("scale", scale),
                        ("slotHeight", slot_height), ("root.iconArtBottom", art_bottom)):
        expr = expr.replace(name, str(value))
    expr = expr.replace("Math.max", "max")
    return eval(expr, {"max": max})  # noqa: S307 - arithmetic over literals


class ArtHitbox(unittest.TestCase):
    def test_the_geometry_is_the_art_above_the_slot(self):
        # The macOS look at this desktop's scale: 47px icons mean 43px of art
        # in a 58px slot, so at the 1.6 wave peak ~18px is drawn above it.
        self.assertAlmostEqual(overhang(43, 1.6, 58, 7.5), 18.3, places=3)
        # At rest nothing overhangs, so a resting tile keeps its exact slot.
        self.assertEqual(overhang(43, 1.0, 58, 7.5), 0)
        # A shorter slot (no room under the art) still only reports the excess.
        self.assertEqual(overhang(43, 1.0, 43, 0), 0)

    def test_every_wave_tile_extends_its_click_area(self):
        for name, alias in TILES.items():
            text = (ROOT / "components" / name).read_text(encoding="utf-8")
            self.assertIn(
                f"readonly property real artOverhang: root ? root.artOverhang({alias}.magnifyScale, {alias}.height) : 0",
                text, f"{name}: the tile must take its overhang from the shared rule")
            self.assertIn(f"anchors.topMargin: -{alias}.artOverhang", text,
                          f"{name}: the click area must grow with the drawn art")

    def test_the_window_mask_reaches_the_drawn_art(self):
        card = CARD.read_text(encoding="utf-8")
        self.assertRegex(card, r"hitboxTop: Math\.max\(Style\.space\(18\), root \? root\.artRise",
                         "the input mask must cover the largest magnified artwork")
        self.assertIn("margin: root ? root.artRise + Style.space(4) : 0", card,
                      "the card's hover region must reach the art, or the wave collapses above it")
        dock = DOCK.read_text(encoding="utf-8")
        self.assertIn("readonly property real artRise: Math.max(0, root.maxIconArt - root.iconSlot + root.iconArtBottom)",
                      dock, "artRise is the one measure of how far the art rises")
        self.assertRegex(dock, r"dockHeadroom: Math\.max\(Style\.space\(56\), root\.artRise",
                         "the window has to be tall enough to mask and draw the art")


if __name__ == "__main__":
    unittest.main()
