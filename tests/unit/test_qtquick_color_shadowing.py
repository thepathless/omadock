"""Runtime QML must qualify palette references as `Commons.Color` on Qt 6.12+.

Qt 6.12 added a `Color` singleton to QtQuick. An unqualified `Color` reference
(or `target: Color`) resolves to QtQuick.Color instead of `qs.Commons`' `Color`
palette singleton, leaving shell colours `undefined` and failing the Omarchy
Plugin Marketplace compatibility check (`qt612-unqualified-color`).

Every runtime .qml file that touches `Color` must import `qs.Commons as Commons`
and qualify accesses as `Commons.Color.*` / `target: Commons.Color`.
`QML_DIR` overrides the tree (to verify the guard fails on regressions).
"""
import os
import pathlib
import re
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
QML_DIR = pathlib.Path(os.environ.get("QML_DIR", ROOT))

BARE_COLOR_PROP = re.compile(r"(?<![.\w$])Color(?=\.\w)")
BARE_TARGET_COLOR = re.compile(r"\btarget\s*:\s*Color\b")
QUALIFIED_COLOR = re.compile(r"\bCommons\.Color\b")
COMMONS_ALIAS = re.compile(r"^import\s+qs\.Commons\s+as\s+Commons\s*$", re.M)
STRING_OR_COMMENT = re.compile(r"//[^\n]*|/\*[\s\S]*?\*/|\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'")


def _code_only(text):
    return STRING_OR_COMMENT.sub(lambda m: "\n" * m.group(0).count("\n"), text)


def violations(directory):
    """Every runtime .qml file with bare `Color` or missing `Commons` alias."""
    found = []
    for path in sorted(directory.rglob("*.qml")):
        rel_parts = path.relative_to(directory).parts
        if rel_parts[0] in ("experiment", "tests"):
            continue
        rel = str(path.relative_to(directory))
        code = _code_only(path.read_text(encoding="utf-8"))
        if re.search(r"\bproperty\s+\w+\s+Color\b", code):
            continue
        if BARE_COLOR_PROP.search(code) or BARE_TARGET_COLOR.search(code):
            found.append(f"{rel}: unqualified Color reference (use Commons.Color)")
            continue
        if QUALIFIED_COLOR.search(code) and not COMMONS_ALIAS.search(code):
            found.append(f"{rel}: uses Commons.Color without 'import qs.Commons as Commons'")
    return found


class QtQuickColorShadowing(unittest.TestCase):
    def test_no_unqualified_color_in_runtime_qml(self):
        self.assertEqual(violations(QML_DIR), [])

    def test_the_rule_can_fail(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp = pathlib.Path(tmp)
            (tmp / "Bare.qml").write_text(
                "import QtQuick\nimport qs.Commons\nItem { color: Color.accent }\n",
                encoding="utf-8",
            )
            (tmp / "Target.qml").write_text(
                "import QtQuick\nimport qs.Commons\nConnections { target: Color }\n",
                encoding="utf-8",
            )
            (tmp / "NoAlias.qml").write_text(
                "import QtQuick\nimport qs.Commons\nItem { color: Commons.Color.accent }\n",
                encoding="utf-8",
            )
            (tmp / "Clean.qml").write_text(
                "import QtQuick\nimport qs.Commons as Commons\nItem { color: Commons.Color.accent }\n",
                encoding="utf-8",
            )
            caught = violations(tmp)
            self.assertEqual(len(caught), 3, caught)
            self.assertIn("Bare.qml", caught[0])
            self.assertIn("NoAlias.qml", caught[1])
            self.assertIn("Target.qml", caught[2])


if __name__ == "__main__":
    unittest.main()
