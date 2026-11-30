#!/usr/bin/env python3
"""A click on the visible top of a magnified icon must open the app.

The wave draws a tile's artwork upward from the slot floor, so at the macOS
look's 1.6 peak roughly 18px of icon is painted above the slot. The tile's
MouseArea used to stop at the slot edge, so that strip was decoration: the
click landed in the card's padding and nothing happened.

Three separate expressions of that rise fixed the click but left the next
surface free to drift: the dock's input mask and the card's hover region read
one formula, each tile's click area another, and a label's callout a third
built from its own box. One rule now owns the geometry - DockStyleLogic.artBox
returns the art's height, bottom, top edge and rise - and everything that has
to agree about where the drawn art ends reads it.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
STYLE_LOGIC = ROOT / "components" / "logic" / "DockStyleLogic.qml"
CARD = ROOT / "components" / "DockCard.qml"
DOCK = ROOT / "Dock.qml"
LABEL = ROOT / "components" / "DockLabel.qml"

# Every tile the wave scales: file -> the id it reads its own geometry from.
TILES = {
    "DockItem.qml": "item",
    "DockAppGroupItem.qml": "gitem",
    "DockFolderItem.qml": "fitem",
    "DockIconButton.qml": "btn",
    "DockDriveItem.qml": "ditem",
}


def art_box_body():
    text = STYLE_LOGIC.read_text(encoding="utf-8")
    m = re.search(r"function artBox\(root, scale, slotHeight\) \{\n(.*?)\n  \}", text, re.S)
    return m.group(1) if m else ""


def art_box(base_icon_art, scale, slot_height, art_bottom):
    """The one rule, evaluated for literals: what a tile draws and where."""
    body = art_box_body()
    top_line = re.search(r"var top = (.*)", body)
    assert top_line, "DockStyleLogic.artBox must measure the art's top"
    expr = top_line.group(1)
    for name, value in (("h", slot_height), ("root.iconArtBottom", art_bottom),
                        ("art", base_icon_art * scale)):
        expr = re.sub(rf"\b{re.escape(name)}\b", str(value), expr)
    top = eval(expr, {})  # noqa: S307 - arithmetic over literals
    return {"top": top, "rise": max(0, -top)}


class ArtHitbox(unittest.TestCase):
    def test_one_rule_owns_the_art_geometry(self):
        body = art_box_body()
        self.assertTrue(body, "DockStyleLogic.artBox not found")
        # The box is the four numbers every surface needs, from one formula.
        self.assertIn("var art = root.baseIconArt * scale", body)
        self.assertIn("var top = h - root.iconArtBottom - art", body)
        self.assertIn("rise: Math.max(0, -top)", body)
        # The old tile-facing wrapper is gone: artBox is the only geometry.
        style = STYLE_LOGIC.read_text(encoding="utf-8")
        self.assertNotIn("function artOverhang(", style,
                         "artOverhang must not survive beside artBox as a second rule")

    def test_the_geometry_is_the_art_above_the_slot(self):
        # The macOS look at this desktop's scale: 47px icons mean 43px of art
        # in a 58px slot, so at the 1.6 wave peak ~18px is drawn above it.
        self.assertAlmostEqual(art_box(43, 1.6, 58, 7.5)["rise"], 18.3, places=3)
        self.assertAlmostEqual(art_box(43, 1.6, 58, 7.5)["top"], -18.3, places=3)
        # At rest nothing overhangs, so a resting tile keeps its exact slot.
        self.assertEqual(art_box(43, 1.0, 58, 7.5)["rise"], 0)
        self.assertAlmostEqual(art_box(43, 1.0, 58, 7.5)["top"], 7.5, places=3)
        # A shorter slot (no room under the art) still only reports the excess.
        self.assertEqual(art_box(43, 1.0, 43, 0)["rise"], 0)

    def test_every_wave_tile_extends_its_click_area(self):
        for name, alias in TILES.items():
            text = (ROOT / "components" / name).read_text(encoding="utf-8")
            self.assertIn(
                f"readonly property real artOverhang: root ? root.artBox({alias}.magnifyScale, {alias}.height).rise : 0",
                text, f"{name}: the tile must take its overhang from the one rule")
            self.assertIn(f"anchors.topMargin: -{alias}.artOverhang", text,
                          f"{name}: the click area must grow with the drawn art")

    def test_the_window_mask_reaches_the_drawn_art(self):
        card = CARD.read_text(encoding="utf-8")
        self.assertRegex(card, r"hitboxTop: Math\.max\(Style\.space\(18\), root \? root\.artRise",
                         "the input mask must cover the largest magnified artwork")
        self.assertIn("margin: root ? root.artRise + Style.space(4) : 0", card,
                      "the card's hover region must reach the art, or the wave collapses above it")
        dock = DOCK.read_text(encoding="utf-8")
        self.assertIn(
            "readonly property real artRise: styleLogic.artBox(root, Math.max(root.zoomPeak, root.magnifyPeak)).rise",
            dock, "the dock's mask height is the one rule at the largest scale")
        self.assertIn("function artBox(scale, slotHeight) { return styleLogic.artBox(root, scale, slotHeight) }",
                      dock, "the root must expose the one rule to its components")
        self.assertRegex(dock, r"dockHeadroom: Math\.max\(Style\.space\(56\), root\.artRise",
                         "the window has to be tall enough to mask and draw the art")

    def test_the_tooltip_anchor_reads_the_same_rule(self):
        label = LABEL.read_text(encoding="utf-8")
        self.assertIn("label.root.artBox(label.iconScale, label.iconBox ? label.iconBox.height : 0).top",
                      label, "the callout's gap must come from the same box as the click area")
        self.assertNotIn("label.root.baseIconArt : 0) * label.iconScale", label,
                         "the label must not carry its own copy of the rise formula")
        self.assertIn("readonly property real macGap: label.artRise + Style.space(6)", label)


if __name__ == "__main__":
    unittest.main()
