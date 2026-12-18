# omadock

Zero-CPU, Wayland-native application dock for [Omarchy](https://omarchy.org) built with Quickshell and Hyprland.

[![Release](https://img.shields.io/github/v/release/thepathless/omadock?style=flat-square)](https://github.com/thepathless/omadock/releases)
[![CI](https://github.com/thepathless/omadock/actions/workflows/ci.yml/badge.svg)](https://github.com/thepathless/omadock/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/license-MIT-blue?style=flat-square)](LICENSE)

![omadock Liquid Glass dock on Omarchy desktop](assets/preview-desktop.png)

## Quick Start

```bash
# Install and enable
omarchy plugin add https://github.com/thepathless/omadock.git --enable --yes

# Update
omarchy plugin update omadock --yes

# Remove (and restore Omarchy's built-in floating dock if desired)
omarchy plugin remove omadock --yes
omarchy plugin enable omarchy.dock
```

Install recommended Hyprland keybindings (`Super+D`, `Super+M`, `Super+Shift+M`) into `~/.config/hypr/bindings.lua`:

```bash
~/.config/omarchy/plugins/omadock/scripts/bind-keys.sh
```

## Features

- **Zero-CPU autohide** — event-driven `BorderSurface` edge reveal, mapped-window AABB overlap checks, and kernel/netlink watchers with zero background polling timers.
- **Liquid Glass & theming** — optical directional Fresnel rim and corner-prism refraction shader (`shaders/liquidglass.frag`), compositor blur control, custom/theme gradients, film grain, and icon styles (`original`, `mono`, `pixel`, `dots`).
- **Wave & hover physics** — cosine-falloff magnification wave or single-tile zoom, lift/glow/glitch shaders, floating hover chips (`dock` or `macos` callout), and wheel-cycled Screencopy window previews with cached first-frame stills and instant handoff between icons.

![omadock wave magnification and hover callouts](assets/demo-hover.gif)

- **Window state & parking** — 3-state per-window indicators (focused accent bar, open dot, minimized ring, `+N` overflow), configurable click-to-minimize (`active`, `all`, `off`), docked `special:minimized` preview tiles with tiling slot recovery, and opt-in parked windows in hover previews (`minimizedInPreviews`).
- **Attention & launch motion** — macOS-style attention bounce policies (`brief`, `once`, `focus`, `off`) with separate window/notification policies, hidden-dock icon peeks (`hiddenBounce`), and launch bounces for apps opened from the launcher (`launchBounceFrom`).
- **Folders, app groups & drives** — drag-to-group icon collections, bounded folder stacks (`stack` or `grid`), automatic USB drive tiles with safe eject, and file drag-and-drop launching.

![omadock translucent app group popup](assets/showcase-groups.png)

- **Multi-monitor & panel layouts** — floating dock or full-width edge `panel` (`center`, `left`, `right`, `spread`, `taskbar` alignment with minute-precision clock), split sections, and per-monitor window filtering.
- **Developer HUD & sticky badges** — notification counts persisted across shell restarts, `scripts/omadock-task.sh` command progress badges (`running`, `success`, `error`), and terminal host attribution (`antigravity`, `btop`).
- **Searchable Settings panel** — fuzzy search across 102 controls, prerequisite links, desktop icon-theme switcher, preset manager, and English/Polish localization (`i18n/`).

![omadock searchable Settings panel in Liquid Glass](assets/showcase-settings.png)

## Shipped Presets

Every preset is applied live without restart via **Dock Settings -> Presets** or `qs -p /usr/share/omarchy/shell ipc call omadock applyPreset "<name>"`:

| Preset | Layout & Material | Behavior Highlights |
| :--- | :--- | :--- |
| `thepathless:ristretto` | Floating dock, dot-matrix icon look, theme backdrop | Compact zero-noise daily driver setup |
| `macOS` | Floating frosted shelf, wave magnification, macOS callout chips | Focus/cycle windows, minimized preview tiles |
| `Liquid Glass` | Optical Fresnel rim shader, inner corner refraction, translucent popups | Dynamic pointer specular highlight, blurred backdrops |
| `WhiteSur` | High-opacity light shelf, rounded icon geometry | Crisp light-surface contrast without blur |
| `Windows` | Full-width edge `panel`, `taskbar` alignment, clock widget | Anchored Start launcher, active underline pills |

## Configuration & Keybindings

Configuration persists in `~/.config/omarchy/omadock.json` and pinned apps live in `~/.config/omarchy/dock.json`. External edits reload atomically through `CappedFileView` without restarting Quickshell.

- **Mouse gestures**: left-click to launch/focus/restore, middle-click for a new instance, scroll wheel to cycle window previews, drag between pins to reorder or dwell over an icon to form a group, right-click any item or the dock surface for context actions.
- **IPC control**: call any dock action directly with `qs -p /usr/share/omarchy/shell ipc call omadock <method>` (`reveal`, `hide`, `toggleVisibility`, `openSettings`, `applyPreset`, `reportTask`, `apps`).
- **Native Apps shortcut override** (Omarchy 4.5+ in `~/.config/hypr/bindings.lua`):

```lua
o.rebind("SUPER + ALT + SPACE", "Apps", "omarchy-shell omadock apps")
```

For manual keybinds:

```lua
o.bind("SUPER + D", "Toggle omadock", "exec qs -p /usr/share/omarchy/shell ipc call omadock toggleVisibility")
o.bind("SUPER + M", "Minimize focused window", "exec qs -p /usr/share/omarchy/shell ipc call omadock minimizeActive")
hl.unbind("SUPER + SHIFT + M")
o.bind("SUPER + SHIFT + M", "Restore oldest minimized", "exec qs -p /usr/share/omarchy/shell ipc call omadock restoreLast")
```

## Verification & Compatibility

Tested against Omarchy 4.5+ (`omarchy 4.5.0`, `quickshell 0.3.2`, `hyprland 0.56.2`, `qt6 6.12.0`). Parked windows are stored on Hyprland's `special:minimized` workspace and restore to their original or active workspace cleanly.

Run local validation and tests against your checkout:

```bash
omarchy plugin validate .
./tests/manifest-check.sh .
./tests/smoke-test.sh
node --test tests/unit/*.test.js tests/unit/*.test.mjs
python3 -B -m unittest discover -s tests/unit -p 'test_*.py'
```

Pull requests must target `experimental`; `main` receives verified release promotions.

## Notes

- **Live reload**: edits to `omadock.json` and `dock.json` apply automatically; restart Quickshell with `omarchy restart shell` only after editing plugin QML/JS files.
- **Liquid Glass backdrop**: set `showBackground: true` and `glassStyle: "liquid"` (or apply the `Liquid Glass` preset) to enable live optical edge refraction; `Settings` and `AppGrid` continue wearing Liquid Glass even when `showBackground` is disabled on the bar.
- **Zero-CPU design**: no polling timers run at idle; folder/drive scans, terminal host lookups, and Hyprland AABB overlap checks run strictly on demand.

## Documentation

- [Configuration Reference](docs/CONFIGURATION.md) — complete `omadock.json` defaults, Liquid Glass keys, labels, indicators, and behavior flags.
- [Controls, Keybindings & IPC](docs/CONTROLS-AND-IPC.md) — full gesture table, Hyprland Lua bindings, and IPC API.
- [Architecture, Translations & Verification](docs/CONTRIBUTING-AND-I18N.md) — module map, `i18n/` workflow, unit/static/live verification gates.
- [Changelog](docs/CHANGELOG.md) — release history (`v4.0.1` through `v4.17.0`).
- [Supporters & Contributors](SPONSORS.md) — contributors and sponsors.

## License

MIT License — see [LICENSE](LICENSE). Bundled [Silkscreen](fonts/OFL.txt) pixel font under SIL OFL 1.1.

Maintenance & multi-output hardware testing can be supported via [GitHub Sponsors](https://github.com/thepathless) or [Polar.sh](https://polar.sh/thepathless).
