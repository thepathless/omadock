"""Regression guards for popup borders, Liquid Glass gating, label dismissal, and logic purity.

Captures invariants verified during the v4.16.0 pass that do not throw when
lost:
  1. Popups and PresetThumb must gate Liquid Glass styling on `surfaceGlass > 0`
     (and `showBackground`), never hiding borders when Liquid Glass intensity
     is 0 or dock background is off.
  2. OverflowPopup cells must follow `pop.ink` / `pop.surfaceColor` so Liquid
     Glass custom surfaces stay readable.
  3. DockContextMenu must pair `Color.menu.text` with a dark-lifted
     `Color.menu.background` glass fill rather than a custom `dockBgColor`.
  4. DockLabel hover chips must suppress immediately (`popupOpen`) whenever any
     dock menu/popup opens so the callout never floats over menu rows.
  5. DockDragLogic must read its explicit `card` parameter, never outer
     `cardWrapper`, and DockGroupsLogic must reject whitespace-only names.
  6. LocalAppLibrary must run its fallback icon scan even if `gsettings` fails
     with no staged `icons.theme`.
  7. AppGridHost must not clobber native theme bindings unless Liquid Glass
     is active, and must restore reactive theme bindings when turned off.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class PopupAndGlassGuards(unittest.TestCase):
    def test_liquid_popups_require_positive_surface_glass(self):
        for rel in (
            "components/AppGroupPopup.qml",
            "components/FolderPopup.qml",
            "components/StartMenu.qml",
        ):
            src = read(rel)
            self.assertIn(
                'root.glassStyle === "liquid" && root.surfaceGlass > 0',
                src,
                f"{rel} must not drop popup borders when surfaceGlass is 0",
            )
        style_logic = read("components/logic/DockStyleLogic.qml")
        self.assertIn(
            'if (root.glassStyle === "liquid" && root.surfaceGlass > 0)',
            style_logic,
            "popupSurface must only reduce opacity when surfaceGlass > 0",
        )
        thumb = read("components/PresetThumb.qml")
        self.assertNotRegex(
            thumb,
            r'visible:\s*thumb\.val\("glassStyle",\s*"off"\)\s*!==\s*"liquid"',
            "PresetThumb must keep border visible when liquid surfaceGlass is 0 or backdrop is off",
        )

    def test_context_menu_and_overflow_palette_contrast(self):
        ctx = read("components/DockContextMenu.qml")
        self.assertIn(
            'readonly property bool liquidGlass: !!root && root.showBackground && root.glassStyle === "liquid" && root.surfaceGlass > 0',
            ctx,
        )
        self.assertIn("contextGlass.tintedMenuFill(", ctx)

        overflow = read("components/OverflowPopup.qml")
        self.assertIn("Util.alpha(pop.ink, 0.08)", overflow)
        self.assertIn("pop.liquidGlass ? pop.surfaceColor : Commons.Color.menu.background", overflow)
        self.assertNotIn("color: Color.menu.text", overflow)
        self.assertNotIn("color: Commons.Color.menu.text", overflow)

    def test_hover_callout_dismisses_on_popup_open(self):
        label = read("components/DockLabel.qml")
        self.assertIn("readonly property bool popupOpen:", label)
        self.assertIn("!label.popupOpen", label)
        self.assertIn("!(!!label.style && label.style.hover && label.popupOpen)", label)

    def test_drag_logic_uses_card_param_and_group_rename_trims(self):
        drag = read("components/logic/DockDragLogic.qml")
        self.assertNotRegex(drag, r"\bcardWrapper\b")

        groups = read("components/logic/DockGroupsLogic.qml")
        self.assertRegex(
            groups,
            r'var trimmed = String\(newName \|\| ""\)\.trim\(\)\s+if \(!groupId \|\| !trimmed\) return',
        )

    def test_local_app_library_scans_without_theme(self):
        lib = read("components/LocalAppLibrary.qml")
        self.assertIn("if (!localAppLibrary.hasIconIndex && !iconIndexScan.running) localAppLibrary.refreshIcons()", lib)

    def test_app_grid_preserves_reactive_theme_bindings(self):
        grid = read("components/AppGridHost.qml")
        self.assertIn("if (!liquidOn && !decor.applied) return", grid)
        self.assertIn("l.menuBackground", grid)
        self.assertIn("l.menuBorderSpec", grid)
        self.assertNotRegex(grid, r"\bsurfaces:\s*surfaces\b")

        layer = read("components/LiquidGlassLayer.qml")
        self.assertIn("readonly property color menuBackground:", layer)
        self.assertIn("function menuBorderSpec(", layer)
        self.assertIn("function tintedMenuFill(", layer)


if __name__ == "__main__":
    unittest.main()
