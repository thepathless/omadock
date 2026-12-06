#!/usr/bin/env python3
"""scripts/icon-theme.sh: the list it prints, the files an apply writes, and
the install/apply failure paths a real user hits.

Every apply below runs against a throwaway HOME and a stub `gsettings` on
PATH: the real dconf would be the live desktop's icon theme, and a test must
never change that (a sandbox HOME does not scope gsettings — measured, it is a
D-Bus call into the session). Installs use a stub `git`; no network is touched.
"""
import os
import re
import shutil
import signal
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts" / "icon-theme.sh"


def pinned_commit():
    """The full commit the script's WhiteSur download names."""
    match = re.search(r"^WHITESUR_COMMIT=([0-9a-f]{40})$", SCRIPT.read_text(), re.M)
    if not match:
        raise AssertionError("scripts/icon-theme.sh has no pinned WHITESUR_COMMIT")
    return match.group(1)


def run(args, home, path=None, extra_env=None, script=None):
    env = dict(os.environ)
    env["HOME"] = str(home)
    if path is not None:
        env["PATH"] = path
    if extra_env:
        env.update(extra_env)
    return subprocess.run(["bash", str(script or SCRIPT)] + args,
                          capture_output=True, text=True, env=env)


def write_theme(home, theme, complete=True):
    """A theme directory, optionally the index-only husk a killed copy leaves."""
    base = home / ".local/share/icons" / theme
    base.mkdir(parents=True, exist_ok=True)
    (base / "index.theme").write_text("[Icon Theme]\nName=%s\n" % theme)
    if complete:
        (base / "apps").mkdir(exist_ok=True)
        (base / "apps" / "app.svg").write_text("<svg/>")
    return base


class ListThemes(unittest.TestCase):
    def test_each_line_is_id_pipe_name_pipe_inherits(self):
        done = run(["list"], Path(tempfile.mkdtemp()))
        self.assertEqual(done.returncode, 0, done.stderr)
        lines = [l for l in done.stdout.splitlines() if l]
        self.assertGreater(len(lines), 0, "no icon theme found on this host")
        for line in lines:
            m = re.fullmatch(r"([A-Za-z0-9][A-Za-z0-9._+-]*)\|([^|]+)\|([^|]*)", line)
            self.assertIsNotNone(m, line)

    def test_lookup_fallbacks_are_not_offered(self):
        done = run(["list"], Path(tempfile.mkdtemp()))
        ids = {l.split("|")[0] for l in done.stdout.splitlines() if l}
        self.assertFalse(ids & {"hicolor", "locolor", "default", "default-dark"})

    def test_an_index_only_husk_is_not_advertised_until_it_has_artwork(self):
        home = Path(tempfile.mkdtemp())
        base = write_theme(home, "WhiteSur", complete=False)
        done = run(["list"], home)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertNotIn("WhiteSur", done.stdout)
        (base / "apps").mkdir()
        (base / "apps" / "app.svg").write_text("<svg/>")
        done = run(["list"], home)
        self.assertIn("WhiteSur|WhiteSur|", done.stdout)

    def test_artwork_behind_a_symlinked_size_directory_still_counts(self):
        home = Path(tempfile.mkdtemp())
        shared = home / ".local/share/icons/Shared/apps"
        shared.mkdir(parents=True)
        (shared / "app.svg").write_text("<svg/>")
        base = write_theme(home, "Linked", complete=False)
        (base / "apps").symlink_to("../Shared/apps")
        done = run(["list"], home)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn("Linked|Linked|", done.stdout)

    def test_space_and_non_ascii_ids_are_not_offered(self):
        home = Path(tempfile.mkdtemp())
        write_theme(home, "Bad Theme")
        write_theme(home, "Tëma")
        done = run(["list"], home)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertNotIn("Bad Theme", done.stdout)
        self.assertNotIn("Tëma", done.stdout)


class ApplyTheme(unittest.TestCase):
    def setUp(self):
        self.home = Path(tempfile.mkdtemp())
        self.bin = Path(tempfile.mkdtemp())
        self.log = self.bin / "gsettings.log"
        stub = self.bin / "gsettings"
        stub.write_text("#!/usr/bin/env bash\nprintf '%s\\n' \"$*\" >> " + str(self.log) + "\nexit 0\n")
        stub.chmod(0o755)
        # A stub PATH keeps dconf untouched; coreutils come from the real PATH.
        self.path = str(self.bin) + ":" + os.environ.get("PATH", "/usr/bin:/bin")

    def apply(self, theme):
        return run(["apply", theme], self.home, self.path)

    def test_apply_writes_the_places_the_desktop_reads(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-theme-name=Adwaita-dark\n")
        staged = self.home / ".local/state/omarchy/current/theme"
        staged.mkdir(parents=True)
        (staged / "icons.theme").write_text("Yaru-yellow\n")

        done = self.apply("Papirus")
        self.assertEqual(done.returncode, 0, done.stderr)

        self.assertIn("set org.gnome.desktop.interface icon-theme Papirus", self.log.read_text())
        self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Papirus\ngtk-theme-name=Adwaita-dark\n")
        self.assertEqual((self.home / ".config/gtk-4.0/settings.ini").read_text(), "[Settings]\ngtk-icon-theme-name=Papirus\n")
        self.assertEqual((self.home / ".icons/default/index.theme").read_text(), "[Icon Theme]\nInherits=Papirus\n")
        self.assertEqual((staged / "icons.theme").read_text(), "Papirus\n")

    def test_an_existing_icon_key_is_replaced_not_duplicated(self):
        write_theme(self.home, "Yaru")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\ngtk-theme-name=Adwaita-dark\n")
        self.assertEqual(self.apply("Yaru").returncode, 0)
        self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Yaru\ngtk-theme-name=Adwaita-dark\n")

    def test_kde_and_qt_files_are_only_touched_when_present(self):
        write_theme(self.home, "Papirus")
        self.assertEqual(self.apply("Papirus").returncode, 0)
        self.assertFalse((self.home / ".config/kdeglobals").exists())
        self.assertFalse((self.home / ".config/qt6ct/qt6ct.conf").exists())

        kde = self.home / ".config/kdeglobals"
        kde.write_text("[General]\nColorScheme=BreezeDark\n\n[Icons]\nTheme=Adwaita\n")
        qt = self.home / ".config/qt6ct/qt6ct.conf"
        qt.parent.mkdir(parents=True)
        qt.write_text("[Appearance]\nstyle=kvantum\nicon_theme=Adwaita\n")
        self.assertEqual(self.apply("Papirus").returncode, 0)
        self.assertEqual(kde.read_text(), "[General]\nColorScheme=BreezeDark\n\n[Icons]\nTheme=Papirus\n")
        self.assertEqual(qt.read_text(), "[Appearance]\nstyle=kvantum\nicon_theme=Papirus\n")

    def test_the_key_in_another_kde_section_is_preserved(self):
        write_theme(self.home, "Papirus")
        kde = self.home / ".config/kdeglobals"
        kde.parent.mkdir(parents=True)
        # Every section of a real file, not just one: the old rewrite deleted
        # each Theme= line in the file and wrote one under [Icons].
        before = ("# hand-edited\n[General]\nTheme=Breeze\nColorScheme=BreezeDark\n\n"
                  "[Icons]\nTheme=Adwaita\nAppearance=1\n\n"
                  "[KDE]\nTheme=BreezeDark-Theme\nSingleClick=false\n\n"
                  "[Colors:View]\nTheme=Colour-Section-Theme\n\n"
                  "[Icons-Scale]\nTheme=Scaled-Theme\n")
        kde.write_text(before)
        self.assertEqual(self.apply("Papirus").returncode, 0)
        self.assertEqual(kde.read_text(), before.replace("Theme=Adwaita", "Theme=Papirus"))

    def test_a_theme_removed_after_the_list_was_read_is_refused(self):
        base = write_theme(self.home, "Papirus")
        self.assertEqual(self.apply("Papirus").returncode, 0)
        before = self.log.read_text()
        shutil.rmtree(base)
        done = self.apply("Papirus")
        self.assertEqual(done.returncode, 6, done.stderr)
        self.assertIn("not installed", done.stderr)
        self.assertEqual(self.log.read_text(), before, "gsettings must not run for a missing theme")

    def test_uppercase_ids_are_applicable(self):
        write_theme(self.home, "MixedCase")
        done = self.apply("MixedCase")
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn("icon-theme MixedCase", self.log.read_text())

    def test_space_and_non_ascii_ids_are_refused_before_any_write(self):
        for bad in ["../etc", "a b", "Bad Theme", "Tëma", "日本", "$(id)", "a;b", ""]:
            done = self.apply(bad)
            self.assertEqual(done.returncode, 2, bad)
            self.assertIn("invalid theme id", done.stderr)
        self.assertFalse(self.log.exists(), "gsettings must not be called for a rejected id")
        self.assertFalse((self.home / ".config/gtk-3.0/settings.ini").exists())

    def test_managed_symlinks_are_refused_before_any_setting_changes(self):
        write_theme(self.home, "Papirus")
        managed = self.home / "managed-config"
        managed.mkdir(parents=True)
        for rel in (
            ".config/gtk-3.0/settings.ini",
            ".config/gtk-4.0/settings.ini",
            ".config/kdeglobals",
            ".config/qt5ct/qt5ct.conf",
            ".config/qt6ct/qt6ct.conf",
            ".icons/default/index.theme",
            ".local/state/omarchy/current/theme/icons.theme",
        ):
            with self.subTest(rel=rel):
                home = Path(tempfile.mkdtemp())
                write_theme(home, "Papirus")
                target_file = home / "store.conf"
                target_file.write_text("managed\n")
                link = home / rel
                link.parent.mkdir(parents=True, exist_ok=True)
                link.symlink_to(target_file)
                done = run(["apply", "Papirus"], home, self.path)
                self.assertEqual(done.returncode, 7, done.stderr)
                self.assertIn("managed symlink", done.stderr)
                self.assertEqual(done.stdout.strip(), "")
                self.assertTrue(link.is_symlink())
                self.assertEqual(os.readlink(link), str(target_file))
                self.assertEqual(target_file.read_text(), "managed\n")
                self.assertFalse(self.log.exists(), "gsettings must not run before symlink check")
                # Dangling symlink (missing target) must still be refused intact.
                target_file.unlink()
                done2 = run(["apply", "Papirus"], home, self.path)
                self.assertEqual(done2.returncode, 7, done2.stderr)
                self.assertTrue(link.is_symlink())
                shutil.rmtree(home, ignore_errors=True)

    def test_write_failure_surfaces_nonzero_without_partial_changes_or_success_output(self):
        write_theme(self.home, "Papirus")
        qt6 = self.home / ".config/qt6ct/qt6ct.conf"
        qt6.parent.mkdir(parents=True)
        qt6.write_text("[Appearance]\nicon_theme=Adwaita\n")
        qt6.chmod(0o444)
        try:
            done = self.apply("Papirus")
            self.assertNotEqual(done.returncode, 0)
            self.assertTrue(done.stderr.strip())
            self.assertEqual(done.stdout.strip(), "")
            self.assertFalse(self.log.exists(), "gsettings must not run when a target is unwritable")
            self.assertFalse((self.home / ".config/gtk-3.0/settings.ini").exists())
            self.assertEqual(qt6.read_text(), "[Appearance]\nicon_theme=Adwaita\n")
            self.assertEqual(list(qt6.parent.glob("qt6ct.conf.*")), [])
        finally:
            qt6.chmod(0o644)

        # Runtime failure during commit (stub mv fails) must surface stderr/non-zero and clean temp files.
        bad_mv = self.bin / "mv"
        bad_mv.write_text("#!/usr/bin/env bash\nexit 1\n")
        bad_mv.chmod(0o755)
        try:
            done_mv = self.apply("Papirus")
            self.assertNotEqual(done_mv.returncode, 0)
            self.assertIn("failed", done_mv.stderr)
            self.assertEqual(done_mv.stdout.strip(), "")
            self.assertEqual(list((self.home / ".config/gtk-3.0").glob("settings.ini.*")), [])
        finally:
            bad_mv.unlink()

    def test_non_directory_ancestors_are_refused_before_any_change(self):
        for rel_file in (".config/gtk-4.0", ".icons/default", ".icons", ".config"):
            with self.subTest(rel_file=rel_file):
                home = Path(tempfile.mkdtemp())
                write_theme(home, "Papirus")
                blocker = home / rel_file
                blocker.parent.mkdir(parents=True, exist_ok=True)
                blocker.write_text("not-a-directory\n")
                done = run(["apply", "Papirus"], home, self.path)
                self.assertNotEqual(done.returncode, 0)
                self.assertIn("not a directory", done.stderr)
                self.assertEqual(done.stdout.strip(), "")
                self.assertFalse(self.log.exists(), "gsettings must not run with a non-directory ancestor")
                if rel_file != ".config":
                    self.assertFalse((home / ".config/gtk-3.0/settings.ini").exists())
                self.assertEqual(blocker.read_text(), "not-a-directory\n")
                shutil.rmtree(home, ignore_errors=True)

    def test_mid_apply_failure_rolls_back_all_modified_and_created_files(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        # Fail only on the second `mv` invocation (gtk-4.0 commit), letting the
        # atomic rollback `mv` for gtk-3.0 succeed.
        real_mv = shutil.which("mv")
        count_file = self.bin / "mv-count"
        bad_mv2 = self.bin / "mv"
        bad_mv2.write_text(
            "#!/usr/bin/env bash\n"
            f"n=$(cat '{count_file}' 2>/dev/null || echo 0)\n"
            "n=$((n + 1))\n"
            f"printf '%s\\n' \"$n\" > '{count_file}'\n"
            "if [ \"$n\" -eq 2 ]; then exit 1; fi\n"
            f"exec '{real_mv}' \"$@\"\n"
        )
        bad_mv2.chmod(0o755)
        try:
            done = self.apply("Papirus")
            self.assertNotEqual(done.returncode, 0)
            self.assertEqual(done.stdout.strip(), "")
            self.assertFalse(self.log.exists(), "gsettings must not run if file writes failed")
            self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Adwaita\n")
            self.assertFalse((self.home / ".config/gtk-4.0").exists())
            self.assertFalse((self.home / ".icons").exists())
        finally:
            bad_mv2.unlink()

    def test_gsettings_failure_rolls_back_config_files_and_surfaces_error(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        kde = self.home / ".config/kdeglobals"
        kde.write_text("[Icons]\nTheme=Adwaita\n")
        stub = self.bin / "gsettings"
        stub.write_text("#!/usr/bin/env bash\necho 'dconf read-only' >&2\nexit 1\n")
        stub.chmod(0o755)
        done = self.apply("Papirus")
        self.assertNotEqual(done.returncode, 0)
        self.assertIn("gsettings failed", done.stderr)
        self.assertIn("dconf read-only", done.stderr)
        self.assertEqual(done.stdout.strip(), "")
        self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Adwaita\n")
        self.assertEqual(kde.read_text(), "[Icons]\nTheme=Adwaita\n")
        self.assertFalse((self.home / ".config/gtk-4.0").exists())
        self.assertFalse((self.home / ".icons").exists())

    def test_rollback_skips_unwritten_targets_including_concurrent_omarchy_update(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        staged = self.home / ".local/state/omarchy/current/theme/icons.theme"
        staged.parent.mkdir(parents=True)
        staged.write_text("Yaru-yellow\n")
        real_mv = shutil.which("mv")
        count_file = self.bin / "mv-count-unwritten"
        stub_mv = self.bin / "mv"
        # First mv commits gtk-3.0; right as gtk-4.0 fails, a concurrent theme switch
        # writes a newer icons.theme before rollback starts. Rollback must not overwrite it.
        stub_mv.write_text(
            "#!/usr/bin/env bash\n"
            f"n=$(cat '{count_file}' 2>/dev/null || echo 0)\n"
            "n=$((n + 1))\n"
            f"printf '%s\\n' \"$n\" > '{count_file}'\n"
            "if [ \"$n\" -eq 2 ]; then\n"
            f"  printf 'Tokyo-Night\\n' > '{staged}'\n"
            "  exit 1\n"
            "fi\n"
            f"exec '{real_mv}' \"$@\"\n"
        )
        stub_mv.chmod(0o755)
        try:
            done = self.apply("Papirus")
            self.assertNotEqual(done.returncode, 0)
            self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Adwaita\n")
            self.assertEqual(staged.read_text(), "Tokyo-Night\n")
            self.assertFalse((self.home / ".config/gtk-4.0").exists())
        finally:
            stub_mv.unlink()

    def test_rollback_preserves_concurrent_change_to_owned_target_and_concurrent_dir_entry(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        staged = self.home / ".local/state/omarchy/current/theme/icons.theme"
        staged.parent.mkdir(parents=True)
        staged.write_text("Yaru-yellow\n")
        extra_in_icons = self.home / ".icons/default/custom.cursor"
        stub = self.bin / "gsettings"
        # Simulate a concurrent Omarchy update to icons.theme and a concurrent file
        # dropped inside newly created ~/.icons/default after this apply wrote them.
        stub.write_text(
            "#!/usr/bin/env bash\n"
            f"printf 'Tokyo-Night\\n' > '{staged}'\n"
            f"printf 'cursor\\n' > '{extra_in_icons}'\n"
            "echo 'dconf error' >&2\n"
            "exit 1\n"
        )
        stub.chmod(0o755)
        done = self.apply("Papirus")
        self.assertNotEqual(done.returncode, 0)
        self.assertIn("preserving concurrent change", done.stderr)
        self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Adwaita\n")
        self.assertEqual(staged.read_text(), "Tokyo-Night\n")
        self.assertEqual(extra_in_icons.read_text(), "cursor\n")
        self.assertFalse((self.home / ".config/gtk-4.0").exists())

    def test_failed_rollback_retains_recovery_data_with_manifest(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        tmpdir = Path(tempfile.mkdtemp())
        stub = self.bin / "gsettings"
        stub.write_text(
            "#!/usr/bin/env bash\n"
            f"chmod 0444 '{gtk3}'\n"
            f"chmod 0555 '{gtk3.parent}'\n"
            "exit 1\n"
        )
        stub.chmod(0o755)
        try:
            done = run(["apply", "Papirus"], self.home, self.path, {"TMPDIR": str(tmpdir)})
            self.assertNotEqual(done.returncode, 0)
            self.assertIn("recovery data retained at", done.stderr)
            retained = list(tmpdir.glob(".omadock-theme-apply.*"))
            self.assertEqual(len(retained), 1, done.stderr)
            manifest = (retained[0] / "recovery.tsv").read_text()
            self.assertIn(str(gtk3), manifest)
            pre_files = list(retained[0].glob("pre_*"))
            self.assertTrue(any("gtk-icon-theme-name=Adwaita" in p.read_text() for p in pre_files))
        finally:
            gtk3.parent.chmod(0o755)
            gtk3.chmod(0o644)
            shutil.rmtree(tmpdir, ignore_errors=True)

    def test_rollback_checks_file_and_active_theme_dir_identity_with_identical_bytes(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        # 1. Symlinked Omarchy active theme dir swapped to another theme holding identical icons.theme
        state_base = self.home / ".local/state/omarchy/current"
        state_base.mkdir(parents=True)
        theme_a = self.home / "theme-a"
        theme_b = self.home / "theme-b"
        theme_a.mkdir()
        theme_b.mkdir()
        (theme_b / "icons.theme").write_text("Papirus\n")
        theme_link = state_base / "theme"
        theme_link.symlink_to(theme_a)
        stub = self.bin / "gsettings"
        stub.write_text(
            "#!/usr/bin/env bash\n"
            f"ln -sfn '{theme_b}' '{theme_link}'\n"
            "exit 1\n"
        )
        stub.chmod(0o755)
        done = self.apply("Papirus")
        self.assertNotEqual(done.returncode, 0)
        self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Adwaita\n")
        self.assertTrue((theme_b / "icons.theme").is_file(),
                        "rollback must not remove the swapped theme's byte-identical icons.theme")
        self.assertEqual((theme_b / "icons.theme").read_text(), "Papirus\n")

        # 2. Same directory, destination file atomically replaced (new inode) with identical bytes
        home2 = Path(tempfile.mkdtemp())
        try:
            write_theme(home2, "Papirus")
            staged_dir = home2 / ".local/state/omarchy/current/theme"
            staged_dir.mkdir(parents=True)
            staged = staged_dir / "icons.theme"
            staged.write_text("OldTheme\n")
            repl = home2 / "new-icons"
            repl.write_text("Papirus\n")
            stub2 = self.bin / "gsettings"
            stub2.write_text(
                "#!/usr/bin/env bash\n"
                f"mv -f '{repl}' '{staged}'\n"
                "exit 1\n"
            )
            stub2.chmod(0o755)
            done2 = run(["apply", "Papirus"], home2, self.path)
            self.assertNotEqual(done2.returncode, 0)
            self.assertEqual(staged.read_text(), "Papirus\n")
            self.assertIn("preserving concurrent change", done2.stderr)
        finally:
            shutil.rmtree(home2, ignore_errors=True)

    def test_failed_atomic_rollback_preserves_live_file_and_retains_backup(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        tmpdir = Path(tempfile.mkdtemp())
        real_mv = shutil.which("mv")
        count_file = self.bin / "mv-count-atomic-fail"
        stub_mv = self.bin / "mv"
        # First mv commits gtk-3.0; second mv (gtk-4.0) fails AND atomic rollback mv fails.
        # Even though gtk-3.0 is mode 0644 (writable), no non-atomic cp overwrite may occur.
        stub_mv.write_text(
            "#!/usr/bin/env bash\n"
            f"n=$(cat '{count_file}' 2>/dev/null || echo 0)\n"
            "n=$((n + 1))\n"
            f"printf '%s\\n' \"$n\" > '{count_file}'\n"
            "if [ \"$n\" -ge 2 ]; then exit 1; fi\n"
            f"exec '{real_mv}' \"$@\"\n"
        )
        stub_mv.chmod(0o755)
        try:
            done = run(["apply", "Papirus"], self.home, self.path, {"TMPDIR": str(tmpdir)})
            self.assertNotEqual(done.returncode, 0)
            self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Papirus\n")
            self.assertEqual(list(gtk3.parent.glob("settings.ini.rollback.*")), [])
            self.assertIn("recovery data retained at", done.stderr)
            retained = list(tmpdir.glob(".omadock-theme-apply.*"))
            self.assertEqual(len(retained), 1, done.stderr)
            self.assertIn(str(gtk3), (retained[0] / "recovery.tsv").read_text())
            self.assertTrue(any("gtk-icon-theme-name=Adwaita" in p.read_text()
                                for p in retained[0].glob("pre_*")))
        finally:
            stub_mv.unlink()
            shutil.rmtree(tmpdir, ignore_errors=True)


    def test_the_theme_switch_lock_is_held_while_the_apply_writes(self):
        write_theme(self.home, "Papirus")
        lock = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp") / "omarchy-theme-set.lock"
        stub = self.bin / "gsettings"
        # gsettings is the last thing an apply does before it succeeds, so if the
        # lock is free here it was never held across the writes.
        stub.write_text(
            "#!/usr/bin/env bash\n"
            f"if flock -n '{lock}' true; then printf 'free\\n' >> {self.log}; "
            f"else printf 'held\\n' >> {self.log}; fi\n"
            "exit 0\n"
        )
        stub.chmod(0o755)
        done = self.apply("Papirus")
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(self.log.read_text().strip(), "held",
                         "an apply must join Omarchy's theme-set lock while it writes")

    def test_a_theme_switch_in_flight_warns_and_does_not_fail_the_apply(self):
        write_theme(self.home, "Papirus")
        lock = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp") / "omarchy-theme-set.lock"
        holder = subprocess.Popen(
            ["bash", "-c", f"exec 7>'{lock}' && flock -w 10 7 && sleep 6"],
            start_new_session=True)
        try:
            deadline = time.time() + 5
            while time.time() < deadline:
                if subprocess.run(["flock", "-n", str(lock), "true"],
                                  capture_output=True).returncode != 0:
                    break
                time.sleep(0.05)
            done = run(["apply", "Papirus"], self.home, self.path,
                       {"OMADOCK_THEME_LOCK_WAIT": "1"})
            self.assertEqual(done.returncode, 0, done.stderr)
            self.assertEqual(done.stdout.strip(), "Papirus")
            self.assertIn("theme switch is in progress", done.stderr)
        finally:
            os.killpg(holder.pid, signal.SIGTERM)
            holder.wait(timeout=5)

    def test_a_theme_directory_swapped_after_the_identity_check_cannot_receive_the_rollback(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        current = self.home / ".local/state/omarchy/current"
        theme_dir = current / "theme"
        theme_dir.mkdir(parents=True)
        (theme_dir / "icons.theme").write_text("Yaru-yellow\n")
        # omarchy-theme-set's swap, placed in the one window an identity check
        # cannot cover: after the check, before the take. The stub fires when
        # the rollback creates its take slot, which needs a live directory, and
        # leaves a replacement theme holding identical bytes.
        marker = self.bin / "swapped"
        real_mktemp = shutil.which("mktemp")
        stub_mktemp = self.bin / "mktemp"
        stub_mktemp.write_text(
            "#!/usr/bin/env bash\n"
            "case \"$*\" in\n"
            "  *rollback*|*omadock-take*)\n"
            f"    if [ ! -f '{marker}' ]; then touch '{marker}'; rm -rf '{theme_dir}'; "
            f"mkdir -p '{theme_dir}'; printf 'Papirus\\n' > '{theme_dir}/icons.theme'; fi ;;\n"
            "esac\n"
            f"exec '{real_mktemp}' \"$@\"\n"
        )
        stub_mktemp.chmod(0o755)
        stub = self.bin / "gsettings"
        stub.write_text("#!/usr/bin/env bash\necho 'dconf error' >&2\nexit 1\n")
        stub.chmod(0o755)
        try:
            done = self.apply("Papirus")
            self.assertNotEqual(done.returncode, 0)
            self.assertEqual((theme_dir / "icons.theme").read_text(), "Papirus\n",
                             "the theme that replaced current/theme keeps its own icons.theme")
            # The directory the target lived in is gone, so there is nothing to
            # revert and nothing to keep for recovery: the rollback says so.
            self.assertIn("preserving concurrent removal", done.stderr)
            self.assertNotIn("recovery data retained", done.stderr)
            self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Adwaita\n")
        finally:
            stub_mktemp.unlink()

    def test_a_write_landing_right_after_the_commit_is_not_rolled_back(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        current = self.home / ".local/state/omarchy/current"
        staged = current / "theme" / "icons.theme"
        staged.parent.mkdir(parents=True)
        staged.write_text("Yaru-yellow\n")
        # A writer lands between this run's rename and its identity record: the
        # same bytes, a new inode. Rolling that file back would clobber it.
        real_mv = shutil.which("mv")
        stub_mv = self.bin / "mv"
        stub_mv.write_text(
            "#!/usr/bin/env bash\n"
            "target=$2\n"
            "[ \"${1:-}\" = \"--\" ] && target=$3\n"
            "case \"$target\" in\n"
            "  ./icons.theme|*current/theme/icons.theme)\n"
            f"    '{real_mv}' \"$@\" || exit $?\n"
            f"    printf 'Papirus\\n' > '{staged}.conc' && '{real_mv}' -f '{staged}.conc' '{staged}'\n"
            "    exit 0 ;;\n"
            "esac\n"
            f"exec '{real_mv}' \"$@\"\n"
        )
        stub_mv.chmod(0o755)
        stub = self.bin / "gsettings"
        stub.write_text("#!/usr/bin/env bash\necho 'dconf error' >&2\nexit 1\n")
        stub.chmod(0o755)
        try:
            done = self.apply("Papirus")
            self.assertNotEqual(done.returncode, 0)
            self.assertIn("failed updating", done.stderr)
            self.assertEqual(staged.read_text(), "Papirus\n",
                             "the concurrent write must survive the rollback")
            self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Adwaita\n")
        finally:
            stub_mv.unlink()


    def test_a_write_between_the_check_and_the_restore_survives(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        current = self.home / ".local/state/omarchy/current"
        staged = current / "theme" / "icons.theme"
        staged.parent.mkdir(parents=True)
        staged.write_text("Yaru-yellow\n")
        # A settings writer that does not take Omarchy's theme lock rewrites the
        # file after the rollback's pre-flight check and before the mutation: it
        # must keep what it wrote, and the revert must be abandoned instead.
        marker = self.bin / "written"
        real_mktemp = shutil.which("mktemp")
        stub_mktemp = self.bin / "mktemp"
        stub_mktemp.write_text(
            "#!/usr/bin/env bash\n"
            "case \"$*\" in\n"
            "  *rollback*|*omadock-take*)\n"
            f"    if [ ! -f '{marker}' ]; then touch '{marker}'; printf 'Adwaita-dark\\n' > '{staged}'; fi ;;\n"
            "esac\n"
            f"exec '{real_mktemp}' \"$@\"\n"
        )
        stub_mktemp.chmod(0o755)
        stub = self.bin / "gsettings"
        stub.write_text("#!/usr/bin/env bash\necho 'dconf error' >&2\nexit 1\n")
        stub.chmod(0o755)
        try:
            done = self.apply("Papirus")
            self.assertNotEqual(done.returncode, 0)
            self.assertEqual(staged.read_text(), "Adwaita-dark\n",
                             "the writer's newer revision must survive the rollback")
            self.assertIn("preserving concurrent change", done.stderr)
            self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Adwaita\n")
        finally:
            stub_mktemp.unlink()

    def test_a_write_landing_while_the_revision_is_held_wins(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        current = self.home / ".local/state/omarchy/current"
        theme_dir = current / "theme"
        theme_dir.mkdir(parents=True)
        (theme_dir / "icons.theme").write_text("Yaru-yellow\n")
        # The writer creates a fresh file at the path while the rollback holds
        # the revision it took: the path now holds something newer, so it wins
        # and the held revision is reported, never installed over it.
        marker = self.bin / "recreated"
        real_mv = shutil.which("mv")
        stub_mv = self.bin / "mv"
        stub_mv.write_text(
            "#!/usr/bin/env bash\n"
            "case \"$*\" in\n"
            "  *omadock-take*)\n"
            f"    if [ ! -f '{marker}' ] && [ \"$(pwd -P)\" = '{theme_dir}' ]; then\n"
            f"      touch '{marker}'; '{real_mv}' \"$@\" || exit $?;\n"
            f"      printf 'Adwaita-dark\\n' > '{theme_dir}/icons.theme'; exit 0\n"
            "    fi ;;\n"
            "esac\n"
            f"exec '{real_mv}' \"$@\"\n"
        )
        stub_mv.chmod(0o755)
        stub = self.bin / "gsettings"
        stub.write_text("#!/usr/bin/env bash\necho 'dconf error' >&2\nexit 1\n")
        stub.chmod(0o755)
        try:
            done = self.apply("Papirus")
            self.assertNotEqual(done.returncode, 0)
            self.assertEqual((theme_dir / "icons.theme").read_text(), "Adwaita-dark\n",
                             "the revision that appeared while the file was held must win")
            self.assertIn("rollback failed restoring", done.stderr)
            self.assertIn("kept at", done.stderr)
            self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Adwaita\n")
        finally:
            stub_mv.unlink()

    def test_a_file_this_apply_created_is_not_removed_after_a_concurrent_write(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        current = self.home / ".local/state/omarchy/current"
        (current / "theme").mkdir(parents=True)
        (current / "theme" / "icons.theme").write_text("Yaru-yellow\n")
        # gtk-4.0/settings.ini did not exist before this apply, so reverting it
        # means removing it - unless a writer got there first. The writer lands
        # after the pre-flight check and before the mutation, in the one turn
        # each protocol has: the take, or the removal itself.
        gtk4_dir = self.home / ".config/gtk-4.0"
        gtk4 = gtk4_dir / "settings.ini"
        marker = self.bin / "written4"
        real_rm = shutil.which("rm")
        real_mv = shutil.which("mv")
        stub_rm = self.bin / "rm"
        stub_rm.write_text(
            "#!/usr/bin/env bash\n"
            f"if [ ! -f '{marker}' ] && [ \"$(pwd -P)\" = '{gtk4_dir}' ] && [ \"${{2:-}}\" = './settings.ini' ]; then\n"
            f"  touch '{marker}'; printf 'Adwaita\\n' > './settings.ini'\n"
            "fi\n"
            f"exec '{real_rm}' \"$@\"\n"
        )
        stub_rm.chmod(0o755)
        stub_mv = self.bin / "mv"
        stub_mv.write_text(
            "#!/usr/bin/env bash\n"
            f"if [ ! -f '{marker}' ] && [ \"$(pwd -P)\" = '{gtk4_dir}' ] && [ \"${{2:-}}\" = './settings.ini' ] &&\n"
            "   case \"$*\" in *omadock-take*) true ;; *) false ;; esac; then\n"
            f"  touch '{marker}'; printf 'Adwaita\\n' > './settings.ini'\n"
            "fi\n"
            f"exec '{real_mv}' \"$@\"\n"
        )
        stub_mv.chmod(0o755)
        stub = self.bin / "gsettings"
        stub.write_text("#!/usr/bin/env bash\necho 'dconf error' >&2\nexit 1\n")
        stub.chmod(0o755)
        try:
            done = self.apply("Papirus")
            self.assertNotEqual(done.returncode, 0)
            self.assertTrue(gtk4.exists(), "the writer's file must not be removed")
            self.assertEqual(gtk4.read_text(), "Adwaita\n")
            self.assertIn("preserving concurrent change", done.stderr)
        finally:
            stub_rm.unlink()
            stub_mv.unlink()

    def test_open_write_descriptor_prevents_unlink_and_preserves_newer_write(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        current = self.home / ".local/state/omarchy/current"
        theme_dir = current / "theme"
        theme_dir.mkdir(parents=True)
        staged = theme_dir / "icons.theme"
        staged.write_text("Yaru-yellow\n")
        # 1. A writer modifies $taken right after comparison: the revert must
        # detect the newer content before moving/unlinking and hand it back.
        real_cmp = shutil.which("cmp")
        stub_cmp = self.bin / "cmp"
        marker = self.bin / "cmp-postwrite"
        tmpdir = Path(tempfile.mkdtemp())
        stub_cmp.write_text(
            "#!/usr/bin/env bash\n"
            f"'{real_cmp}' \"$@\"\n"
            "rc=$?\n"
            f"if [ \"$rc\" -eq 0 ] && [ ! -f '{marker}' ] && case \"$*\" in *omadock-take*) true ;; *) false ;; esac; then\n"
            f"  touch '{marker}'\n"
            "  for a in \"$@\"; do case \"$a\" in *omadock-take*) printf 'Adwaita-fd\\n' > \"$a\" ;; esac; done\n"
            "fi\n"
            "exit $rc\n"
        )
        stub_cmp.chmod(0o755)
        stub = self.bin / "gsettings"
        stub.write_text("#!/usr/bin/env bash\necho 'dconf error' >&2\nexit 1\n")
        stub.chmod(0o755)
        try:
            done = run(["apply", "Papirus"], self.home, self.path, {"TMPDIR": str(tmpdir)})
            self.assertNotEqual(done.returncode, 0)
            self.assertEqual(staged.read_text(), "Adwaita-fd\n",
                             "post-comparison open-FD write must be handed back, not unlinked")
            self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Adwaita\n")
        finally:
            stub_cmp.unlink()
            shutil.rmtree(tmpdir, ignore_errors=True)

        # 2. A live background process holds an O_RDWR descriptor across rollback
        # (both pre-existing `staged` and newly-created `gtk-4.0/settings.ini`):
        # _has_write_fd catches it cleanly and neither overwrites nor unlinks it.
        home2 = Path(tempfile.mkdtemp())
        try:
            write_theme(home2, "Papirus")
            td2 = home2 / ".local/state/omarchy/current/theme"
            td2.mkdir(parents=True)
            st2 = td2 / "icons.theme"
            st2.write_text("Yaru-yellow\n")
            gtk4_2 = home2 / ".config/gtk-4.0/settings.ini"
            pid_file = home2 / "writer.pid"
            done_flag = home2 / "writer.ready"
            stub2 = self.bin / "gsettings"
            stub2.write_text(
                "#!/usr/bin/env bash\n"
                f"python3 -c 'import os,time,sys; f1=os.open(sys.argv[1], os.O_RDWR); f2=os.open(sys.argv[2], os.O_RDWR); open(sys.argv[3],\"w\").write(\"1\"); time.sleep(2)' '{st2}' '{gtk4_2}' '{done_flag}' </dev/null >/dev/null 2>&1 &\n"
                f"echo $! > '{pid_file}'\n"
                f"while [ ! -f '{done_flag}' ]; do sleep 0.01; done\n"
                "exit 1\n"
            )
            stub2.chmod(0o755)
            done2 = run(["apply", "Papirus"], home2, self.path)
            self.assertNotEqual(done2.returncode, 0)
            self.assertEqual(st2.read_text(), "Papirus\n")
            self.assertTrue(gtk4_2.exists(), "created file with open write FD must not be unlinked")
            self.assertIn("preserving concurrent change", done2.stderr)
        finally:
            if (home2 / "writer.pid").exists():
                try:
                    os.kill(int((home2 / "writer.pid").read_text().strip()), signal.SIGKILL)
                except Exception:
                    pass
            shutil.rmtree(home2, ignore_errors=True)

    def test_failed_restore_retains_original_backup_after_returning_plugin_file(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        tmpdir = Path(tempfile.mkdtemp())
        real_cp = shutil.which("cp")
        stub_cp = self.bin / "cp"
        # Let commit backup cp succeed, but fail cp -p when staging the restore
        # in _bound_rollback so _give_back returns gtk3's plugin-edited file.
        stub_cp.write_text(
            "#!/usr/bin/env bash\n"
            "case \"$*\" in\n"
            "  *omadock-take*/restore) exit 1 ;;\n"
            "esac\n"
            f"exec '{real_cp}' \"$@\"\n"
        )
        stub_cp.chmod(0o755)
        stub = self.bin / "gsettings"
        stub.write_text("#!/usr/bin/env bash\necho 'dconf error' >&2\nexit 1\n")
        stub.chmod(0o755)
        try:
            done = run(["apply", "Papirus"], self.home, self.path, {"TMPDIR": str(tmpdir)})
            self.assertNotEqual(done.returncode, 0)
            self.assertEqual(gtk3.read_text(), "[Settings]\ngtk-icon-theme-name=Papirus\n")
            self.assertIn("rollback failed restoring", done.stderr)
            self.assertIn("recovery data retained at", done.stderr)
            retained = list(tmpdir.glob(".omadock-theme-apply.*"))
            self.assertEqual(len(retained), 1, done.stderr)
            self.assertTrue(any("gtk-icon-theme-name=Adwaita" in p.read_text()
                                for p in retained[0].glob("pre_*")),
                            "original backup must be retained when restore fails even after _give_back")
        finally:
            stub_cp.unlink()
            shutil.rmtree(tmpdir, ignore_errors=True)

    def test_recreated_directory_never_receives_held_file_as_child(self):
        write_theme(self.home, "Papirus")
        gtk3 = self.home / ".config/gtk-3.0/settings.ini"
        gtk3.parent.mkdir(parents=True)
        gtk3.write_text("[Settings]\ngtk-icon-theme-name=Adwaita\n")
        current = self.home / ".local/state/omarchy/current"
        theme_dir = current / "theme"
        theme_dir.mkdir(parents=True)
        staged = theme_dir / "icons.theme"
        staged.write_text("Yaru-yellow\n")
        marker = self.bin / "dir-recreated"
        real_mv = shutil.which("mv")
        stub_mv = self.bin / "mv"
        stub_mv.write_text(
            "#!/usr/bin/env bash\n"
            "case \"$*\" in\n"
            "  *omadock-take*)\n"
            f"    if [ ! -f '{marker}' ] && [ \"$(pwd -P)\" = '{theme_dir}' ]; then\n"
            f"      touch '{marker}'; '{real_mv}' \"$@\" || exit $?;\n"
            f"      mkdir '{staged}'; exit 0\n"
            "    fi ;;\n"
            "esac\n"
            f"exec '{real_mv}' \"$@\"\n"
        )
        stub_mv.chmod(0o755)
        stub = self.bin / "gsettings"
        stub.write_text("#!/usr/bin/env bash\necho 'dconf error' >&2\nexit 1\n")
        stub.chmod(0o755)
        try:
            done = self.apply("Papirus")
            self.assertNotEqual(done.returncode, 0)
            self.assertTrue(staged.is_dir())
            self.assertEqual(list(staged.iterdir()), [],
                             "recreated directory must never receive held/stage files as children")
            m = re.search(r"kept at (\S+)", done.stderr)
            self.assertIsNotNone(m, done.stderr)
            kept_path = (theme_dir / m.group(1)) if not os.path.isabs(m.group(1)) else Path(m.group(1))
            self.assertTrue(kept_path.is_file(), f"reported recovery path missing: {kept_path}")
        finally:
            stub_mv.unlink()

class InstallTheme(unittest.TestCase):
    def setUp(self):
        self.home = Path(tempfile.mkdtemp())
        self.bin = Path(tempfile.mkdtemp())
        self.log = self.bin / "gsettings.log"
        stub = self.bin / "gsettings"
        stub.write_text("#!/usr/bin/env bash\nprintf '%s\\n' \"$*\" >> " + str(self.log) + "\nexit 0\n")
        stub.chmod(0o755)
        self.path = str(self.bin) + ":" + os.environ.get("PATH", "/usr/bin:/bin")
        self.git_log = self.bin / "git-calls.log"

    def git(self, body):
        # The script drives five git calls: init, remote add, fetch by commit,
        # detached checkout and the rev-parse that verifies what landed. The
        # stub sees which one it is through $1 (init) or $3 (-C subcommand),
        # and $dir is the repository it was pointed at.
        stub = self.bin / "git"
        stub.write_text(
            "#!/usr/bin/env bash\n"
            "printf '%s\\n' \"$*\" >> " + str(self.git_log) + "\n"
            "dir=\"\"\n"
            "if [ \"${1:-}\" = -C ]; then dir=$2; fi\n" + body
        )
        stub.chmod(0o755)

    def isolated_git(self):
        """A stub that only records calls; nothing is fetched or checked out."""
        self.git("if [ \"${1:-}\" = init ]; then mkdir -p \"$2\"; fi\nexit 1\n")

    def successful_fetch(self, name="WhiteSur", fail_flag=None):
        fail = ""
        if fail_flag is not None:
            fail = (
                "if [ \"${3:-}\" = fetch ] && [ -f \"" + str(fail_flag) + "\" ]; then\n"
                "  rm -f \"" + str(fail_flag) + "\"\n"
                "  printf 'partial' > \"$dir/partial\"\n"
                "  exit 128\n"
                "fi\n"
            )
        self.git(
            "if [ \"${1:-}\" = init ]; then mkdir -p \"$2\"; exit 0; fi\n" + fail +
            "case \"${3:-}\" in\n"
            "  remote) exit 0 ;;\n"
            "  fetch)\n"
            "    mkdir -p \"$dir\"\n"
            "    cat > \"$dir/install.sh\" <<'EOF'\n"
            "#!/usr/bin/env bash\n"
            "while [ $# -gt 0 ]; do case \"$1\" in -d) dest=$2; shift 2;; *) shift;; esac; done\n"
            "mkdir -p \"$dest/" + name + "/apps\"\n"
            "printf '<svg/>' > \"$dest/" + name + "/apps/app.svg\"\n"
            "printf '[Icon Theme]\\nName=" + name + "\\n' > \"$dest/" + name + "/index.theme\"\n"
            "echo \"Installing '" + name + "'...\"\n"
            "EOF\n"
            "    exit 0 ;;\n"
            "  checkout) exit 0 ;;\n"
            "  rev-parse) printf '%s\\n' \"" + pinned_commit() + "\"; exit 0 ;;\n"
            "esac\n"
            "exit 0\n"
        )

    def install(self, extra_env=None, script=None):
        return run(["install"], self.home, self.path, extra_env, script)

    def git_config(self, path, body, extra_env=None):
        path.write_text(body)
        env = {"GIT_CONFIG_GLOBAL": str(path), "GIT_CONFIG_NOSYSTEM": "1",
               "GIT_ASKPASS": "/bin/false", "SSH_ASKPASS": "/bin/false",
               "HTTP_PROXY": "", "HTTPS_PROXY": "", "ALL_PROXY": "",
               "http_proxy": "", "https_proxy": "", "all_proxy": "",
               "NO_PROXY": "*"}
        if extra_env:
            env.update(extra_env)
        return env

    def local_upstream(self, slow=False):
        """A real git repository (tagged like upstream) with a fake installer."""
        repo = self.home / "upstream"
        repo.mkdir()
        subprocess.run(["git", "init", "-q", str(repo)], check=True)
        subprocess.run(["git", "-C", str(repo), "config", "user.email", "test@example.invalid"], check=True)
        subprocess.run(["git", "-C", str(repo), "config", "user.name", "Test"], check=True)
        install = repo / "install.sh"
        delay = "sleep 1\n" if slow else ""
        install.write_text(
            "#!/usr/bin/env bash\n"
            "while [ $# -gt 0 ]; do case \"$1\" in -d) dest=$2; shift 2;; *) shift;; esac; done\n"
            + delay +
            "mkdir -p \"$dest/WhiteSur/apps\"\n"
            "printf '<svg/>' > \"$dest/WhiteSur/apps/app.svg\"\n"
            "printf '[Icon Theme]\\nName=WhiteSur\\n' > \"$dest/WhiteSur/index.theme\"\n"
        )
        subprocess.run(["git", "-C", str(repo), "add", "install.sh"], check=True)
        subprocess.run(["git", "-C", str(repo), "commit", "-qm", "fake upstream"], check=True)
        subprocess.run(["git", "-C", str(repo), "tag", "2026-09-10"], check=True)
        return repo

    def slow_git(self):
        """Real git, with the fetch delayed so two runs overlap for real."""
        real = shutil.which("git")
        stub = self.bin / "git"
        stub.write_text(
            "#!/usr/bin/env bash\n"
            "printf '%s\\n' \"$*\" >> " + str(self.git_log) + "\n"
            "if [ \"${3:-}\" = fetch ]; then sleep 0.4; fi\n"
            "exec " + real + " \"$@\"\n"
        )
        stub.chmod(0o755)

    def script_with_pin(self, sha):
        """The real script with only its pinned constant replaced.

        A local upstream cannot be made to have the production commit's SHA,
        so the real-git tests point the same code at a commit the local
        repository actually serves. The constant itself is asserted by
        test_the_download_names_a_full_commit_and_no_branch_or_tag.
        """
        text = SCRIPT.read_text()
        patched, count = re.subn(r"^WHITESUR_COMMIT=[0-9a-f]{40}$",
                                 "WHITESUR_COMMIT=" + sha, text, flags=re.M)
        self.assertEqual(count, 1, "the script's pinned constant moved")
        path = self.bin / "icon-theme-local-pin.sh"
        path.write_text(patched)
        # The script sources its staging/revert primitives from a sibling file.
        shutil.copy(SCRIPT.parent / "icon-theme-atomic.sh",
                    self.bin / "icon-theme-atomic.sh")
        return path

    def head_of(self, repo):
        return subprocess.check_output(["git", "-C", str(repo), "rev-parse", "HEAD"],
                                       text=True).strip()

    def start_install(self, env, script=None):
        run_env = dict(os.environ, HOME=str(self.home), PATH=self.path)
        run_env.update(env)
        return subprocess.Popen(["bash", str(script or SCRIPT), "install"],
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                text=True, env=run_env)

    def start_slow_fetch(self, body):
        self.git(
            "if [ \"${1:-}\" = init ]; then mkdir -p \"$2\"; exit 0; fi\n"
            "if [ \"${3:-}\" = fetch ]; then\n"
            "  mkdir -p \"$dir\"\n"
            "  printf 'partial fetch' > \"$dir/partial\"\n" + body + "fi\n"
            "exit 0\n"
        )
        env = dict(os.environ, HOME=str(self.home), PATH=self.path)
        return subprocess.Popen(["bash", str(SCRIPT), "install"], stdout=subprocess.PIPE,
                                stderr=subprocess.PIPE, text=True, env=env, start_new_session=True)

    def wait_for_partial_stage(self, proc):
        for _ in range(100):
            stages = list((self.home / ".local/share").glob(".omadock-whitesur.*"))
            if stages and any((s / "src/partial").exists() for s in stages):
                return stages
            if proc.poll() is not None:
                break
            time.sleep(0.05)
        out, err = proc.communicate(timeout=10)
        self.fail("the fetch never reached its partial stage: %s %s" % (out, err))

    def list_ids(self):
        done = run(["list"], self.home)
        self.assertEqual(done.returncode, 0, done.stderr)
        return {line.split("|")[0] for line in done.stdout.splitlines() if line}

    def test_network_failure_leaves_no_theme_and_the_retry_installs(self):
        flag = self.bin / "fail-once"
        flag.write_text("1")
        self.successful_fetch(fail_flag=flag)
        failed = self.install()
        self.assertEqual(failed.returncode, 4, failed.stderr)
        self.assertIn("check your connection", failed.stderr)
        self.assertNotIn("WhiteSur", self.list_ids())
        self.assertFalse((self.home / ".local/share/icons/WhiteSur").exists())

        retried = self.install()
        self.assertEqual(retried.returncode, 0, retried.stderr)
        self.assertEqual(retried.stdout.strip(), "WhiteSur")
        self.assertIn("WhiteSur", self.list_ids())
        self.assertTrue((self.home / ".local/share/icons/WhiteSur/apps").is_dir())
        self.assertEqual(len(list((self.home / ".local/share/icons").glob("WhiteSur*"))), 1)
        self.assertEqual(list((self.home / ".local/share").glob(".omadock-*")), [])

    def test_a_fetch_killed_mid_download_leaves_nothing_advertised_and_retries(self):
        proc = self.start_slow_fetch("sleep 30\n")
        stages = self.wait_for_partial_stage(proc)
        self.assertTrue(stages)
        # The whole session, as a terminal's Ctrl-C or a shell shutdown would:
        # the download dies, the script's trap removes the stage.
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
        proc.communicate(timeout=10)
        self.assertNotEqual(proc.returncode, 0)
        self.assertNotIn("WhiteSur", self.list_ids())
        self.assertFalse((self.home / ".local/share/icons/WhiteSur").exists())
        self.assertEqual(list((self.home / ".local/share").glob(".omadock-*")), [])

        self.successful_fetch()
        retried = self.install()
        self.assertEqual(retried.returncode, 0, retried.stderr)
        self.assertIn("WhiteSur", self.list_ids())
        self.assertEqual(list((self.home / ".local/share").glob(".omadock-*")), [])

    def test_a_kill_9_mid_fetch_is_never_advertised_and_does_not_block_a_retry(self):
        proc = self.start_slow_fetch("sleep 30\n")
        self.wait_for_partial_stage(proc)
        os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
        proc.communicate(timeout=10)
        # SIGKILL cannot run the trap: the stage stays, but it is hidden,
        # outside both icon roots, and has no index.theme, so `list` never
        # advertises it and `apply` cannot reach it.
        self.assertNotIn("WhiteSur", self.list_ids())
        self.assertFalse((self.home / ".local/share/icons/WhiteSur").exists())

        self.successful_fetch()
        retried = self.install()
        self.assertEqual(retried.returncode, 0, retried.stderr)
        self.assertIn("WhiteSur", self.list_ids())
        self.assertTrue((self.home / ".local/share/icons/WhiteSur/index.theme").is_file())
        # The retry holds the lock and sees the dead owner's PID, so the orphan
        # is reclaimed; the theme itself was never advertised.
        self.assertEqual(list((self.home / ".local/share").glob(".omadock-*")), [])

    def test_an_orphan_without_a_pid_file_is_left_alone(self):
        orphan = self.home / ".local/share/.omadock-whitesur.old"
        orphan.mkdir(parents=True)
        (orphan / "partial").write_text("unknown owner")
        self.successful_fetch()
        done = self.install()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertTrue((orphan / "partial").is_file(),
                        "a stage with no proven-dead owner must not be deleted")

    def test_a_real_fetch_against_an_unreachable_remote_is_one_quiet_sentence(self):
        cfg = self.git_config(
            self.bin / "gitconfig-unreachable",
            '[url "https://127.0.0.1:1/blocked/"]\n'
            "\tinsteadOf = https://github.com/vinceliuice/WhiteSur-icon-theme\n",
        )
        cfg["OMADOCK_ICON_TIMEOUT"] = "20"
        failed = self.install(cfg)
        self.assertEqual(failed.returncode, 4, failed.stderr)
        self.assertIn("could not download WhiteSur", failed.stderr)
        self.assertIn("check your connection", failed.stderr)
        # Git's own diagnostics (fatal:, the host, the proxy) belong in the
        # stage log, not in the settings row.
        self.assertNotIn("fatal:", failed.stderr.lower())
        self.assertNotIn("127.0.0.1", failed.stderr)
        self.assertNotIn("WhiteSur", self.list_ids())
        self.assertEqual(list((self.home / ".local/share").glob(".omadock-*")), [])
        self.assertFalse(self.log.exists(), "a failed download must not apply anything")

    def test_a_real_local_remote_installs_once_and_applies_it(self):
        repo = self.local_upstream()
        script = self.script_with_pin(self.head_of(repo))
        cfg = self.git_config(
            self.bin / "gitconfig-local",
            '[url "file://%s"]\n\tinsteadOf = https://github.com/vinceliuice/WhiteSur-icon-theme.git\n' % repo,
        )
        cfg["OMADOCK_ICON_TIMEOUT"] = "30"
        done = self.install(cfg, script=script)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(done.stdout.strip(), "WhiteSur")
        self.assertIn("WhiteSur", self.list_ids())
        self.assertIn("icon-theme WhiteSur", self.log.read_text())
        self.assertEqual(list((self.home / ".local/share").glob(".omadock-*")), [])

    def test_a_remote_that_no_longer_serves_the_commit_fails_loudly(self):
        # The pin is a promise about code that will be executed: when the
        # remote cannot answer for it any more, the install must stop with a
        # sentence naming the commit, never fall back to a tag or branch.
        repo = self.local_upstream()
        gone = "0123456789abcdef0123456789abcdef01234567"
        script = self.script_with_pin(gone)
        cfg = self.git_config(
            self.bin / "gitconfig-gone",
            '[url "file://%s"]\n\tinsteadOf = https://github.com/vinceliuice/WhiteSur-icon-theme.git\n' % repo,
        )
        cfg["OMADOCK_ICON_TIMEOUT"] = "30"
        failed = self.install(cfg, script=script)
        self.assertEqual(failed.returncode, 4, failed.stderr)
        self.assertIn(gone, failed.stderr)
        self.assertIn("could not download WhiteSur", failed.stderr)
        self.assertNotIn("WhiteSur", self.list_ids())
        self.assertEqual(list((self.home / ".local/share").glob(".omadock-*")), [])
        self.assertFalse(self.log.exists())

    def test_a_checkout_that_is_not_the_pinned_commit_is_refused(self):
        # Fetching a commit is not proof of what got fetched: the detached
        # checkout is read back and compared, and a mismatch stops the install
        # before upstream's installer can run.
        self.git(
            "if [ \"${1:-}\" = init ]; then mkdir -p \"$2\"; exit 0; fi\n"
            "case \"${3:-}\" in\n"
            "  remote) exit 0 ;;\n"
            "  fetch) mkdir -p \"$dir\"; printf '#!/bin/sh\\n' > \"$dir/install.sh\"; exit 0 ;;\n"
            "  checkout) exit 0 ;;\n"
            "  rev-parse) printf '%s\\n' 0123456789abcdef0123456789abcdef01234567; exit 0 ;;\n"
            "esac\n"
            "exit 0\n"
        )
        failed = self.install()
        self.assertEqual(failed.returncode, 4, failed.stderr)
        self.assertIn("could not download WhiteSur at the pinned commit", failed.stderr)
        self.assertNotIn("WhiteSur", self.list_ids())
        self.assertFalse((self.home / ".local/share/icons/WhiteSur").exists())
        self.assertFalse(self.log.exists())

    def test_two_real_installs_overlap_without_a_nested_or_duplicate_theme(self):
        repo = self.local_upstream(slow=True)
        script = self.script_with_pin(self.head_of(repo))
        self.slow_git()
        cfg = self.git_config(
            self.bin / "gitconfig-concurrent",
            '[url "file://%s"]\n\tinsteadOf = https://github.com/vinceliuice/WhiteSur-icon-theme.git\n' % repo,
        )
        cfg["OMADOCK_ICON_TIMEOUT"] = "30"
        first = self.start_install(cfg, script)
        second = self.start_install(cfg, script)
        first_out = first.communicate(timeout=30)
        second_out = second.communicate(timeout=30)
        self.assertEqual(first.returncode, 0, first_out)
        self.assertEqual(second.returncode, 0, second_out)

        icons = self.home / ".local/share/icons"
        self.assertFalse((icons / "WhiteSur/WhiteSur").exists(), "one install moved the other's theme into its own directory")
        self.assertEqual(len(list(icons.glob("WhiteSur*"))), 1)
        rows = [line for line in run(["list"], self.home).stdout.splitlines() if line.startswith("WhiteSur|")]
        self.assertEqual(len(rows), 1, rows)
        self.assertTrue((icons / "WhiteSur/index.theme").is_file())
        self.assertEqual(list((self.home / ".local/share").glob(".omadock-*")), [])
        # A serialised pair fetches once: the second waits, then applies the
        # complete theme the first installed.
        fetches = [line for line in self.git_log.read_text().splitlines()
                   if len(line.split()) > 2 and line.split()[2] == "fetch"]
        self.assertEqual(len(fetches), 1, fetches)

    def test_apply_arriving_during_an_install_wins_after_it_finishes(self):
        write_theme(self.home, "Yaru")
        repo = self.local_upstream(slow=True)
        script = self.script_with_pin(self.head_of(repo))
        self.slow_git()
        cfg = self.git_config(
            self.bin / "gitconfig-apply-during-install",
            '[url "file://%s"]\n\tinsteadOf = https://github.com/vinceliuice/WhiteSur-icon-theme.git\n' % repo,
        )
        cfg["OMADOCK_ICON_TIMEOUT"] = "30"
        installing = self.start_install(cfg, script)
        # Wait until the install has its lock and a stage on disk, so apply
        # genuinely arrives in the middle of the fetch rather than before it.
        for _ in range(100):
            if list((self.home / ".local/share").glob(".omadock-whitesur.*")):
                break
            time.sleep(0.05)
        else:
            installing.kill()
            self.fail("the install never staged")
        applied = run(["apply", "Yaru"], self.home, self.path, cfg)
        _out, err = installing.communicate(timeout=30)
        self.assertEqual(installing.returncode, 0, err)
        self.assertEqual(applied.returncode, 0, applied.stderr)
        self.assertEqual((self.home / ".icons/default/index.theme").read_text(),
                         "[Icon Theme]\nInherits=Yaru\n")
        self.assertEqual(self.log.read_text().splitlines()[-1],
                         "set org.gnome.desktop.interface icon-theme Yaru")

    def test_second_install_is_idempotent_and_does_not_fetch_again(self):
        self.successful_fetch()
        first = self.install()
        self.assertEqual(first.returncode, 0, first.stderr)
        calls = self.git_log.read_text().splitlines()
        self.assertTrue(calls)
        # The picker hides the entry once installed; a direct second call must
        # still not download or duplicate anything.
        self.git("exit 99\n")
        second = self.install()
        self.assertEqual(second.returncode, 0, second.stderr)
        self.assertEqual(second.stdout.strip(), "WhiteSur")
        self.assertEqual(self.git_log.read_text().splitlines(), calls, "a complete install must not fetch again")
        self.assertEqual(len(list((self.home / ".local/share/icons").glob("WhiteSur*"))), 1)

    def test_an_index_only_white_sur_is_replaced_by_a_complete_install(self):
        base = write_theme(self.home, "WhiteSur", complete=False)
        self.assertNotIn("WhiteSur", self.list_ids())
        self.successful_fetch()
        done = self.install()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertTrue((base / "apps").is_dir())
        self.assertIn("WhiteSur", self.list_ids())

    def test_install_without_git_refuses_before_touching_anything(self):
        # A PATH holding bash and nothing else: `command -v git` must fail
        # before a download or a write can start.
        os.symlink(shutil.which("bash"), self.bin / "bash")
        done = run(["install"], self.home, str(self.bin))
        self.assertEqual(done.returncode, 3, done.stderr)
        self.assertIn("git is not installed", done.stderr)
        self.assertFalse(self.log.exists())
        self.assertFalse((self.home / ".local/share/icons").exists())

    def test_install_without_flock_refuses_instead_of_racing(self):
        os.symlink(shutil.which("bash"), self.bin / "bash")
        os.symlink(shutil.which("git"), self.bin / "git")
        done = run(["install"], self.home, str(self.bin))
        self.assertEqual(done.returncode, 8, done.stderr)
        self.assertIn("flock is required", done.stderr)
        self.assertFalse((self.home / ".local/share/icons").exists())

    def test_the_download_names_a_full_commit_and_no_branch_or_tag(self):
        # What is fetched here is executed a moment later, so the only name the
        # script may ask the remote for is the full commit: a tag or branch can
        # move. The stub answers rev-parse with the constant, so this also
        # proves the script compares what it checked out against it.
        self.successful_fetch()
        done = self.install()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(done.stdout.strip(), "WhiteSur")
        calls = self.git_log.read_text().splitlines()
        fetches = [line for line in calls if len(line.split()) > 2 and line.split()[2] == "fetch"]
        self.assertEqual(len(fetches), 1, calls)
        self.assertRegex(pinned_commit(), r"^[0-9a-f]{40}$")
        self.assertIn("origin " + pinned_commit(), fetches[0])
        self.assertIn("--depth 1", fetches[0])
        self.assertIn("vinceliuice/WhiteSur-icon-theme", " ".join(calls))
        self.assertIn("checkout --quiet --detach", " ".join(calls))
        self.assertNotIn("--branch", " ".join(calls))
        self.assertNotIn("2026-09-10", " ".join(calls))
        self.assertTrue((self.home / ".local/share/icons/WhiteSur/index.theme").is_file())
        self.assertIn("icon-theme WhiteSur", self.log.read_text())


if __name__ == "__main__":
    unittest.main()
