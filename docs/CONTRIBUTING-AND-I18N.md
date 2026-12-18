# Architecture, Translations, and Verification

## Repository Layout

| Path | Responsibility |
| :--- | :--- |
| `DockHost.qml` | Overlay manifest entrypoint, multi-monitor host, IPC handler, and `AppGridHost`. |
| `Dock.qml` | Single-owner dock state, `PanelWindow` layer, `CappedFileView` watchers, and timers/processes. |
| `DockModel.js` + `Dock*.js` | Pure JS logic modules (pin operations, icon theme chains, labels, layout, marks, fit, tasks, floating workspaces, presets). |
| `components/logic/` | Stateless `QtObject` controllers (`root` first argument, no visual/timer/process items). |
| `components/` & `components/settings/` | QML UI tiles, popups, `LiquidGlassLayer`, `CappedFileView`, and search-indexed Settings panel. |
| `shaders/` | Fragment shaders (`liquidglass.frag`, `glass.frag`, `gradient.frag`, `grain.frag`, `iconstyle.frag`, `hoverfx.frag`) with deterministic `.qsb` bundles. |
| `scripts/` | Bounded Python/bash helpers (`icon-index.sh`, `icon-theme.sh`, `list-folder.py`, `list-drives.py`, `eject-drive.py`, `terminal-hosts.py`, `drop-check.py`, `notification-popups.py`, `omadock-task.sh`, `launch-watch.py`). |
| `i18n/` | Localization catalogs (`en.json`, `pl.json`), loaded via `components/strings/Tr.qml`. |
| `tests/` | Node/Python unit gates (`tests/unit/`), static structure/security/i18n/shader checks (`tests/static/`), live probe suites (`tests/live/`), and benchmarks (`tests/bench/`). |

## Translations (`i18n/`)

On Omarchy 4.5+, `omadock` follows **Setup -> Language** (`omarchy language <code>`) automatically without restart.

1. Copy `i18n/en.json` to `i18n/<code>.json`.
2. Translate string values while keeping `%1`, `%2` placeholders and CLDR plural keys (`one`, `few`, `many`, `other`) intact.
3. Match Omarchy shell terminology (`$OMARCHY_PATH/default/i18n/<code>/shell.json`) where applicable.
4. Verify key and placeholder parity with `node --test tests/unit/i18n.test.mjs`. When adding strings in QML (`Tr.t` / `Tr.tn` / `SettingRow.key`), regenerate `i18n/en.json` via `python3 tests/static/i18n-en.py`.

## Verification Gates

Pull requests must target the `experimental` branch; `main` receives verified release promotions.

```bash
# Syntax & unit tests (identical to CI)
for f in *.js; do node --check "$f" || exit 1; done
node --test tests/unit/*.test.js tests/unit/*.test.mjs
python3 -B -m unittest discover -s tests/unit -p 'test_*.py'

# Static gates: i18n keys, security rules, 800-line/composition-root caps, compiled shaders
python3 tests/static/i18n-en.py --check
python3 tests/static/security-grep.py
python3 tests/static/structure-check.py
REQUIRE_QSB=1 bash tests/static/shaders-in-sync.sh
/usr/lib/qt6/bin/qmllint --silent -I /usr/share/omarchy/shell Dock.qml DockHost.qml components/*.qml components/settings/*.qml components/logic/*.qml components/thumbs/*.qml

# Manifest & live smoke checks
./tests/manifest-check.sh .
omarchy plugin validate .
./tests/smoke-test.sh

# Isolated live Wayland probe suites (config copy under temporary HOME)
./tests/live/presets.sh
./tests/live/teardown.sh
./tests/live/label-metrics.sh
./tests/live/tasks.sh
./tests/live/attention.sh
./tests/live/attention-peek.sh
./tests/live/launch-bounce.sh
./tests/live/interactions.sh
./tests/live/settings-navigation.sh
```
