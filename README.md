<div align="center">

# ❖ omadock ・ オマドック

### *A modern, fluid, zero-CPU application dock engineered for Omarchy Linux*

[![Release](https://img.shields.io/github/v/release/thepathless/omadock?style=for-the-badge&logo=github&logoColor=white&labelColor=1e1e2e&color=6c7086)](https://github.com/thepathless/omadock/releases)
[![CI](https://github.com/thepathless/omadock/actions/workflows/ci.yml/badge.svg)](https://github.com/thepathless/omadock/actions/workflows/ci.yml)
[![Omarchy](https://img.shields.io/badge/omarchy-4.0.3+-cba6f7?style=for-the-badge&logo=archlinux&logoColor=white&labelColor=1e1e2e)](https://omarchy.org)
[![Hyprland](https://img.shields.io/badge/compositor-Hyprland-89b4fa?style=for-the-badge&logo=wayland&logoColor=white&labelColor=1e1e2e)](https://hyprland.org)
[![Quickshell](https://img.shields.io/badge/shell-Quickshell_Qt6-a6e3a1?style=for-the-badge&logo=qt&logoColor=white&labelColor=1e1e2e)](https://quickshell.org)
[![XERJ Corpus Hub](https://img.shields.io/badge/XERJ_Corpus_Hub-Reference_Implementation-89dceb?style=for-the-badge&labelColor=1e1e2e)](https://github.com/xerj-org/xerj)
[![License](https://img.shields.io/badge/license-MIT-fab387?style=for-the-badge&labelColor=1e1e2e)](LICENSE)

<br />

<p align="center">
  <img src="assets/preview-desktop.png" alt="OmaDock v4.15.2: the macOS glass row with the Dock's own callout above the magnified YouTube Music icon, and the Windows taskbar strip beneath it" width="880" style="border-radius: 12px; box-shadow: 0 8px 24px rgba(0,0,0,0.4);" />
</p>

<p align="center">
  <a href="#quick-start"><b>Quick Start</b></a> •
  <a href="#features"><b>Features</b></a> •
  <a href="#2-minimized-preview-tiles"><b>Preview Tiles</b></a> •
  <a href="#customization--theming"><b>Theming</b></a> •
  <a href="#controls-reference"><b>Controls</b></a> •
  <a href="#configuration-reference"><b>Configuration</b></a> •
  <a href="#ipc--keyboard-shortcuts"><b>Keybindings</b></a> •
  <a href="#faq"><b>FAQ</b></a> •
  <a href="#sponsoring-omadock"><b>Sponsor</b></a>
</p>

</div>

---

## Overview

**omadock (オマドック)** is a fluid, zero-CPU application dock for **[Omarchy](https://omarchy.org/)** — Arch, Hyprland, Quickshell.

Crafted in the spirit of **Omakase (おまかせ)**: wave magnification, live window previews, app groups, multi-monitor docks. Beautiful, opinionated, and strictly **0.00% background CPU**.

<p align="center">
  <img src="assets/screenshot-transparent.png" alt="omadock close-up: the frosted glass shelf with colourful app icons and the running marks underneath them" width="700" />
</p>

### Release status

> **This page documents `main`.** [v4.15.2](https://github.com/thepathless/omadock/releases/tag/v4.15.2) ships everything described below, with one geometry rule behind the hover, the click and the callout — and two live suites that measure the wave's ease and a click at the icon's edge, the click now taken with the hover callout open — in the changelog. The release carries 339 Node + 174 Python unit tests.

### Architecture & Recognition

The `v4.15.2` tree is backed by 339 Node.js unit tests, 174 Python checks, and nineteen sandboxed live Wayland integration suites. The v4.15.1 tag carries 339 Node + 171 Python. OmaDock's atomic asynchronous configuration gate (`CappedFileView.qml` and `tests/unit/test_capped_gate.py`) was independently selected for the **[XERJ Corpus Hub](https://github.com/xerj-org/xerj)** as a verified open-source reference implementation for AI coding agents.

### Highlights

- **🌊 Wave magnification** — cosine-falloff dock physics, or classic zoom. Zero coordinate jumping.
- **🪟 Live window previews** — minimized windows park on the dock as thumbnail cards.
- **🔘 3-state window dots** — active, visible, and minimized at a glance.
- **📁 Folders & groups** — folder stacks with recent files, smart app collections, drag-to-group.
- **🪟 Start panel** — the Windows taskbar's button opens the dock's own launcher: every installed app, alphabetical, in the dock's material, closed by Escape, a second press or a click elsewhere.
- **🖥️ Multi-monitor** — one dock per monitor, each showing its own monitor's windows.
- **💾 Removable media** — USB drives dock themselves; safe eject included.
- **🔔 Attention glow & chimes** — bouncing alerts and audio pings.
- **🔴 Sticky notification badges** — counts matching notifications on pinned, running, and foldered apps; folder tiles sum their members. Counts stay until the app is focused — through dismissals, expiry, and shell restarts. These are not unread-message counts.
- **🖥️ CLI app identity** — Antigravity and btop keep their own icons when launched in a terminal; the terminal icon is only a fallback.
- **🏷️ Name labels** — names beside the icons, always on or slid out on hover, readable on any dock fill; tooltips that would only repeat the name stay away. The macOS look's hover name is the Dock's own callout: a dark translucent chip (#2b2b2b at 82%, no border, 5px corners) with fixed near-white ink (#f5f5f5), 13px system sans at regular weight, 8×3px padding, waiting the dock's tooltip delay, a fixed 6px above the *magnified* icon's top and centred on it, for app tiles, app groups and folders alike.
- **⌨️ Keybindings & IPC** — wired for `~/.config/hypr/bindings.lua` out of the box.

---

## Quick Start

### Install

```bash
omarchy plugin add https://github.com/thepathless/omadock.git --enable --yes
```

### Update

```bash
omarchy plugin update omadock --yes
```

### Removal / Uninstall

```bash
omarchy plugin remove omadock --yes
```

On Omarchy 4.5+ OmaDock switches Omarchy's own dock off by default (Settings → Position & visibility → Advanced visibility → Floating workspaces). Bring it back after removing OmaDock:

```bash
omarchy plugin enable omarchy.dock
```

---

## Features

### 1. Three-State Window Indicators

Every icon shows all its windows at a glance: **▬** active · **●** open · **○** minimized. App group tiles carry the same marks — one per member window — with the accent bar on the focused member's window, so a foldered app behaves exactly like a pinned one.

| Window Count | Indicator Visual | Behavior |
| :--- | :--- | :--- |
| **1–4 windows** | `[ ▬ ] [ ● ] [ ○ ] [ ● ]` | Dedicated indicator dot/bar for every individual window. |
| **5 windows** | `[ ▬ ] [ ● ] [ ● ] [ ● ] [ ● ]` | Micro-dot scaling (4px) fits up to 5 instances cleanly. |
| **6+ windows** | `[ ▬ ] [ ● ] [ ● ] [ ● ] [ +N ]` | First 4 instance dots plus a compact `+N` count badge. |

---

### 2. Minimized Preview Tiles

When a window is parked on `special:minimized`, omadock generates a live visual preview tile between your pinned and running applications:

<div align="center">
  <img src="assets/preview-dock.png" alt="A minimized window parked on the dock as a live preview tile, next to the folder tiles" width="560" style="border-radius: 8px;" />
</div>

- **📸→🖱️** Thumbnails appear on minimize; **left-click restores** to the active workspace.
- **📍** Right-click a tile: *Restore Here*, *Restore to Original Workspace*, or *Close*.
- **📦** In `"all"` mode, same-app windows stack into one card with a count badge.
- **🧩** Unpinned apps collapse into their tile — the dock stays uncluttered.

**Window previews in tooltips.** Hovering an app shows thumbnails of its
windows, including ones minimized to the dock's hidden workspace. They are
captured into GPU memory only while the tooltip is open and are never
written to disk. Turn them off in Settings → Apps & windows → Window previews.
An app group's tooltip shows its member windows the same way, with the
focused member's window in front.

---

### 3. Minimize on Click Modes

Configure how clicking a focused app icon behaves (`omadock.json` or the Settings menu):

1. **`"active"` (Default)**: Minimizes the active window and passes focus to the next instance.
2. **`"all"` (Group Batch)**: Simultaneously minimizes all instances of the application in an atomic batch.
3. **`"off"` (Disabled)**: Keeps all windows visible and cycles focus between open instances.

---

### 4. Magnification & Hover Physics

Juan Pablo Zamora's raised-cosine falloff magnification, plus shader hover effects — all six modes in `hoverEffect`:

$$\text{scale}(d) = 1 + (\text{peak} - 1) \cdot \frac{1 + \cos\left(\frac{\pi \cdot d}{R}\right)}{2} \quad \text{for } d \le R$$

- **`"wave"`** — the dock ripples under the cursor; zero feedback drift.
- **`"zoom"`** — only the hovered icon grows.
- **`"lift"`** — the hovered icon rises off the dock.
- **`"glow"`** — the hovered icon blooms with light.
- **`"glitch"`** — a shader-driven chromatic tear on hover.
- **`"off"`** — calm, static geometry.

With an icon style active, `iconHoverOriginal` shows the hovered icon as shipped, and `iconHoverReveal` dissolves it back in as a dithered reveal instead of a hard switch.

<div align="center">
  <img src="assets/demo-hover.gif" width="700" alt="Hovering a dock tile: its neighbours rise in the magnification wave, a tooltip names the app, and the running marks stay under the icons" />
  <br />
  <sub>Hover: the magnification wave, the app's tooltip, and the running marks underneath.</sub>
</div>

---

### 5. Pinned Folder Stacks

Pin directories like `~/Downloads`, `~/Projects`, or custom paths directly to your dock:

- **Files popover** — up to 300 entries with icons, sizes, and relative times.
- **View As** — right-click the folder: *Stack* (a list) or *Folder* (a grid of larger icons, with previews for images and for anything your file manager has already thumbnailed), saved per folder.
- **Browse** — click a subfolder to step into it, **‹** to go back; long folders scroll.
- **Sort By** — right-click the folder: Name, Kind, Date Modified, Date Added or Size, saved per folder.
- **Direct opening** — click any file to open it in its default app (`xdg-open`), or jump to its folder.
- **Drag out** — drag a file from the popover into a file manager, browser or chat app.
- **Drop in** — rest a folder from your file manager over the folder section of the dock for a moment, then drop it to pin it (dropping on an app icon opens it with that app instead).
- **Folder picker** — attach custom folders from Settings through the desktop's file chooser (`omarchy-file-select` / XDG portal).

<div align="center">
  <a href="assets/showcase-folders.png"><img src="assets/showcase-folders.png" width="1000" alt="The folder stack popup on the vantablack theme: six file rows in the dock's translucent plate, above the dock's folder tile" /></a>
  <br />
  <sub><b>Background off, still a folder.</b> The stack keeps the dock's 28% ink plate and 45% rim — no separate popup material.</sub>
</div>

---

### 6. App Group Collections

Organize applications into intelligent macOS / iOS-style folders directly on your dock:

- **2×2 live preview grid** with window dots; the popover tray scales 2–4 columns.
- **Popup stays open** — click cells to launch, switch, minimize and restore repeatedly; each cell shows per-window running/minimized marks, and one click on the tile's indicator dots toggles the folder's focused app.
- **Drag-to-group, drag-to-pin** — drop one icon on another to make a folder.
- **Inline renaming**, saved instantly.
- **Drag-out extraction** — folders auto-dissolve when one app remains.

<div align="center">
  <a href="assets/showcase-groups.png"><img src="assets/showcase-groups.png" width="1000" alt="The Browsers app group popup with five app tiles in the dock's translucent plate, above the browser group tile" /></a>
  <br />
  <sub><b>Background off, still a group.</b> The same 28% plate and 45% rim carry the group's tiles and labels.</sub>
</div>

---

### 7. Removable Media Integration

Zero-CPU hardware integration for removable media and USB storage:

- **udev + udisks2** detection of USB drives, SD cards, and external storage.
- **Tooltips** with capacity, label, and mount status; safe eject/unmount with notifications.

---

### 8. Dock Layout & Alignment

Flexible screen placement tailored to your workflow:

- **`"center"`, `"left"`, `"right"`, `"spread"`, `"taskbar"`** along the bottom edge, with smooth cubic transitions. `"spread"` (Both sides) keeps the apps at the left edge and puts folders and drives at the right; it needs the panel layout or Split sections. `"taskbar"` centres Start together with the application row on the screen, with the tray (the clock and your folders) at the right; it needs the panel layout.
- **Panel layout** (`"layout": "panel"`): a full-width bar on the bottom edge with square corners; alignment moves the icons inside it.
- **Popovers, tooltips, and menus** self-reposition so nothing clips at screen edges.
- **Always fits the screen**: a dock that would be wider than its monitor makes room on its own, in this order: shorter labels, labels folded to their icons (closed pinned apps first), tighter spacing, smaller icons (down to half their size). Only then do items at the end of the row move into a **»** tile, which opens them in a popup (click and right click work as on the dock).

#### Multi-Monitor Docks

Enable **Settings → Position & visibility → Show on all monitors** (or `"multiMonitor": true`) to run a dock on every connected monitor:

- **Per-monitor apps** — each dock lists its own monitor's windows (pinned apps everywhere); `"perMonitorApps": false` mirrors everything.
- **Minimized tiles follow their origin** monitor, whichever dock parked them.
- **Hotplug aware**; keybinds act on the focused monitor first.

---

### 9. FreeDesktop Jump Lists & Zero-CPU Autohide

Deep Linux desktop and compositor integration:

- **FreeDesktop jump lists** — native quick actions straight from `.desktop` files.
- **Drop files on apps** — drag files (or a folder) onto an app icon to open them with it; the icon lights up only when the app declares their types (`MimeType=` in its desktop entry).
- **Media controls** — right-click an app that plays media (Spotify, a browser playing a video…) for *Now Playing* with previous / play-pause / next, through MPRIS.
- **Intelligent autohide** — 2D AABB overlap tests on Hyprland events only. **0.00% CPU**, always.

---

### 10. Notification Badges & CLI App Identity

- Dock icons show a badge counting **matching notifications** (pinned, running, and foldered apps alike); a folder tile sums its members' counts. Counts are **sticky**: one notification bumps the badge by one and the count stays until the app gains focus — dismissing or expiring the popup does not clear it, and neither does a shell restart (the counts live in `~/.local/state/omarchy/omadock-badges.json`). These are not unread-message counts.
- The badge is customizable: `badgeStyle` picks a count pill or a plain dot, `badgePosition` picks the corner of the icon (`"top-right"`, `"top-left"`, `"bottom-right"`, `"bottom-left"`), and `badgeColor` picks accent, urgent red or a neutral pill.
- Terminal-launched apps know who they are: **Antigravity** (`agy`) and **btop** keep their own product icons; the terminal's icon is only a fallback for unknown CLI tools.

---

### 11. Window Preview Cards & Smooth Tooltips

- Hovering an app with several windows shows them as a **card stack of live thumbnails** in the tooltip; the wheel browses the stack (paced by `wheelStepDelay`), a click raises the chosen window.
- **App groups carry the same stack** — the group's tooltip shows its member windows with the focused one in front, and the wheel over the group tile cycles which member the bubble previews; the next click focuses exactly that window.
- Tooltips fade in with a small rise, linger 200 ms after the pointer leaves, and cross-fade from icon to icon along the dock — no re-dwelling as you move.
- Menus, folder stacks, app groups and tooltips live in their own focus-grabbing popup windows while the dock layer hugs the card — dock VRAM cost drops from 194 MiB to 26 MiB.

<div align="center">
  <table>
    <tr>
      <td align="center"><img src="assets/preview-group-cycle-1.png" width="330" alt="An app group's tooltip previewing one member window" /></td>
      <td align="center"><img src="assets/preview-group-cycle-2.png" width="330" alt="After one wheel tick the bubble previews the other member window" /></td>
    </tr>
  </table>
  <img src="assets/preview-group-cycle.gif" width="560" alt="Animated demo: hovering an app group, wheel-cycling its member previews, then clicking to focus the previewed window" />
</div>

---

## Customization & Theming

Right-click the Omarchy logo or empty dock space to access deep customization.

### Settings Panel

Right-clicking either one opens six task-oriented categories, with the existing Omarchy themed switches, sliders, buttons and dropdowns:

| Category | Everyday tasks | Disclosure sections |
|:--|:--|:--|
| **Presets** | Apply, save and manage looks | Shipped and saved looks stay separate |
| **Look** | Background, labels, icons, size, spacing and motion | Surface/border/dividers, label styling, icon effects, shadow/blur/grain |
| **Position & visibility** | Layout, alignment, autohide and monitor selection | Visibility timing, floating workspaces and per-monitor filtering |
| **Apps & windows** | Click-to-minimize, attention, tooltips and previews | Restore behavior, badge styling, alert sound and tooltip timing |
| **Organize dock** | Launcher, removable drives, pinned folders and app groups | Removal warnings, folder colors and group styling |
| **About** | Version, update channel and project links | Credits and acknowledgments |

**Icon theme** is the first row under *Look*: one searchable dropdown lists the icon themes in the standard theme roots (`~/.icons`, `~/.local/share/icons` and `/usr/share/icons`), opens from the theme in use, and applies the one you pick — with the keyboard if you like: type to narrow the list, arrows to move, <kbd>Enter</kbd> to apply, <kbd>Esc</kbd> to close without changing anything. It is the desktop's theme, not a dock option — OmaDock writes the same places the rest of the system reads (`gsettings`, both GTK settings files, `~/.icons/default`, and the KDE/Qt files when they exist), then draws its own icons through it, so the whole desktop changes at once. A set you install later appears in that list without a restart. **Install WhiteSur** leads that list while the macOS Big Sur set is absent: it fetches upstream's GPL project once (pinned to the exact commit of the release verified in October 2026, fetched by commit and checked out detached so a moved tag cannot change what runs, installed into `~/.local/share/icons` with no privilege asked for) and applies it, after which WhiteSur is simply another theme in the list. The WhiteSur *look* preset pairs it with the matching glass shelf.

<div align="center">
  <img src="assets/demo-icon-theme.gif" width="560" alt="Opening the Look page's icon-theme dropdown, typing yar to narrow the installed sets, moving with the arrow keys and pressing Enter to apply one" />
  <br />
  <sub>Icon theme: one searchable dropdown — type to narrow, <kbd>&darr;</kbd> to pick, <kbd>Enter</kbd> applies.</sub>
</div>

Advanced sections start collapsed and remember expansion only until the panel closes. Fuzzy search finds every existing indexed setting by name or synonym (typos included — `pixl` reaches the pixel icon style). Picking a hit opens its category and disclosure, scrolls to the row, highlights it and moves keyboard focus there. A setting with unmet prerequisites remains readable with an explanation and a **Go to prerequisite** link; searching never enables features or changes saved values. In particular, searching for blur strength does not alter Hyprland's global blur size.

Use <kbd>Tab</kbd>/<kbd>Shift+Tab</kbd> to move between controls, arrows then <kbd>Enter</kbd>/<kbd>Space</kbd> for choices, <kbd>Space</kbd> for toggles, and arrows for sliders. Category arrows change category; <kbd>Ctrl+F</kbd> focuses search and <kbd>Enter</kbd> opens its selected result. Changes apply live. Close with <kbd>Esc</kbd>, the close button, or a click outside. The panel also opens through `omarchy-shell omadock openSettings`. No configuration migration is needed; existing values and legacy page entry points are preserved.

<div align="center">
  <img src="assets/demo-settings-search.gif" width="560" alt="Typing pixl into settings search, picking a hit with the arrow keys and pressing Enter jumps to the Pixel controls and flashes the row" />
  <br />
  <sub>Search: a fragment (typos welcome), <kbd>&darr;</kbd> to pick, <kbd>Enter</kbd> to jump and flash the row.</sub>
</div>

The settings at a glance:

<div align="center">
  <table>
    <tr>
      <th align="center" width="33%">Presets</th>
      <th align="center" width="33%">Look</th>
      <th align="center" width="33%">Position & visibility</th>
    </tr>
    <tr>
      <td align="center" valign="top"><img src="assets/preview-settings-1.png" width="240" alt="Presets page: shipped and saved looks, with apply, save and manage" /></td>
      <td align="center" valign="top"><img src="assets/preview-settings-2.png" width="240" alt="Look page: icon theme picker, icon style, labels, size and spacing" /></td>
      <td align="center" valign="top"><img src="assets/preview-settings-3.png" width="240" alt="Position and visibility page: layout, alignment, autohide and monitors" /></td>
    </tr>
    <tr>
      <th align="center" width="33%">Apps & windows</th>
      <th align="center" width="33%">Organize dock</th>
      <th align="center" width="33%">About</th>
    </tr>
    <tr>
      <td align="center" valign="top"><img src="assets/preview-settings-4.png" width="240" alt="Apps and windows page: click to minimize, restore, badges, tooltips and previews" /></td>
      <td align="center" valign="top"><img src="assets/preview-settings-5.png" width="240" alt="Organize dock page: Omarchy button, removable drives, pinned folders and app groups" /></td>
      <td align="center" valign="top"><img src="assets/preview-settings-6.png" width="240" alt="About page: version, update channel, project links and credits" /></td>
    </tr>
  </table>
</div>

- **Shapes**: `Auto (Theme)`, `Rounded`, `Round (Pill)`, `Square`.
- **Opacity**: `Auto (Theme)`, `100%`, `80%`, `65%`, `35%`, `0% (Transparent Specular)`.
- **Placement & Alignment**: `Dock` or `Panel` layout; `Left`, `Center (Default)`, `Right`, `Both sides` and `Taskbar` along the screen edge. `Taskbar` centres Start and apps together, with the clock and folders at the right — and adds the two-line taskbar clock. Applying the shipped **Windows** look sets the panel, the taskbar alignment and always visible for you — the taskbar's shape is part of that preset.
- **Color Presets**: Theme Auto, Pure Black, Mocha, Deep Slate, Midnight Blue, Dark Navy, Emerald Forest, Velvet Ruby.
- **Icon Sizing**: Small (28px), Medium (36px), Large (44px), Extra Large (52px).
- **Icon Styles**: `Original`, `Mono`, `Pixel` (coarse grid) and `Dots` (dithered dot matrix), with grid size, tint, contrast and hover-reveal controls.
- **App Folders & Groups**: Automatic smart collections from running apps, drag-to-group, in-place title renaming, and column scaling.

<div align="center">
  <img src="assets/preview-icon-styles.png" width="700" alt="The same dock rendered with the original, pixel and dot-matrix icon styles (top to bottom), icon tint off and an 8-px grid" />
</div>

---

### Name Labels

*Settings → Look → Labels* puts each item's name to the right of its icon (to the left on a right-aligned dock). **Always** keeps every name out; **On hover** slides a name out over the neighbouring icons after a short rest on the icon, on an opaque pill, so the dock never moves under the pointer. Moving along the dock switches names at once.

<div align="center">
  <img src="assets/preview-labels.png" width="760" alt="Name labels beside the icons on rounded plates that join icon and name into one button" />
</div>

- **Labels**: `Off`, `Always` or `On hover`; **Show on**: `All`, `Apps`, `App groups` or `Folders`.
- **Font**: the theme font, `Sans`, or `Pixel` (bundled Silkscreen); **Size** and **Weight**.
- **Color**: `Auto` (black or white for whatever is behind the icons, gradients included), `Theme` or `Accent`. A name without a background gets a faint outline so it reads on any fill.
- **Background** (always-on labels): none, a `Pill` behind the name, or a `Plate` that joins icon and name like a button; **Corners**: `Dock` (follows the dock's own corners), `Pill` (round ends on every plate, with room so the curve keeps off the icon and the name), `Rounded` or `Square` (square between plates, the outer ones rounded along the dock's edge); whatever the choice, a plate at the end of a strongly rounded dock (a pill) rounds with that end instead of poking out of it. With always-on plates, **Indicators** move the window marks into an upright column `Before icon` or `After name`, so every plate is the same height whatever runs (`Under icon` keeps them below). **Plate height** `Dock` stretches plates to the dock's top and bottom; with plates on, the gap between plates, to the dock's edges and to a divider is one and the same; with split sections every section keeps that gap to its own edges.
- **Reveal**: `Slide`, `Typewriter` or `Scramble`; **Effect**: `Glow` or `Outline`. Lift, glow and glitch hover effects carry the name along with the icon.
- **Max width**: long names drop a subtitle ("Signal - Private Messenger" → "Signal"), then trailing words, and only then end in an ellipsis. Apps without a desktop entry get a readable name instead of their class id.
- **Rename…** in the right-click menu of an app, an app group or a pinned folder edits its name in place (Enter saves, Escape cancels, blank restores the default). An app's name is its label text, also listed under **Names**; a folder's name replaces the directory name on the dock.

With labels on, an item's tooltip shows only when it adds something: window previews, a starting/minimized/workspace hint, or the full name of a shortened label.

<div align="center">
  <img src="assets/preview-settings-labels.png" width="420" alt="Label styling under Look: names beside the icons on plates, with the per-app name fields" />
</div>

---

### One Dock, Every Omarchy Theme

The dock follows your Omarchy theme's palette and wallpaper — three of the twenty-plus themes out of the box:

<div align="center">
  <table>
    <tr>
      <td align="center"><img src="assets/preview-theme-tokyo-night.jpg" width="300" alt="omadock under the Tokyo Night theme" /><br /><sub>Tokyo Night</sub></td>
      <td align="center"><img src="assets/preview-theme-vantablack.jpg" width="300" alt="omadock under the Vantablack theme" /><br /><sub>Vantablack</sub></td>
      <td align="center"><img src="assets/preview-theme-catppuccin-latte.jpg" width="300" alt="omadock under the Catppuccin Latte theme" /><br /><sub>Catppuccin Latte</sub></td>
    </tr>
  </table>
</div>

---

### Presets

*Settings → Presets* saves the current look (background, effects, border, dividers, icons, size and spacing) as a named preset, up to six, each with a small live thumbnail. Apply, update, rename or delete them there, or switch from the dock's right-click menu (*Presets ›*). Presets are kept in `omadock.json` under `presets`. A keybind can apply one by name:

```bash
omarchy-shell omadock applyPreset "Night"
```


<div align="center">
  <img src="assets/demo-presets.gif" width="560" alt="The Presets page with macOS marked active while the dock below changes from ristretto's dot-matrix forest shelf to the macOS glass shelf and back" />
  <br />
  <sub>Presets: one click applies the whole look — shape, fill, icons, labels and spacing — live.</sub>
</div>

### Shipped looks

Four looks ride with the dock and sit ahead of the presets you save — a fresh install with no `omadock.json` still offers every one of them. A shipped look and a saved preset can never appear as two rows under one name: the list carries a name once, and where they collide the preset you saved keeps it (it is the row you can rename, update or delete), so the shipped look of that name sits that one out rather than the other way round. They are read-only (no Update or Delete, and the name cannot be edited), so removing your own presets never removes them. `DockPresets.js` holds the definitions; the shipped keys are the ones that differ from the defaults, and every other key is filled from `DockModel.DEFAULT_LOOK` when the list is built, so a look key added later cannot leak the value the dock happens to hold. Each shipped look also carries its required **setup** (layout, alignment, autohide, Start visibility and click/minimized-window behaviour), so switching away from Windows restores a centered floating dock. macOS focuses/cycles on click and shows separate minimized-window tiles; ristretto keeps the classic click-to-minimize behaviour. Setup applies once, not as a lock: all settings remain adjustable, and tooltip/preview preferences are left alone. Only shipped entries carry setup; a preset you saved is still appearance-only and never moves the dock or changes click behaviour.

| Preset | The look | Built from |
| :--- | :--- | :--- |
| `thepathless:ristretto` | Dot-matrix icons on a Forest gradient with film grain, long custom dividers, the Glitch hover, and no rim or shadow | The maintainer's own dock |
| `macOS` | Floating 27px squircle shelf with frosted white glass (#ffffff, blur on, 0.5px specular rim, soft shadow), 47px artwork, wave fisheye hover magnification, hairline dividers, OmaDock's multi-window marks (accent bar for focused, hollow dot for minimized), and the Dock's hover callout (`labelChip: macos`: dark translucent chip, 5px corners, fixed #f5f5f5 ink, 13px system sans, 6px above the magnified icon) | The modern macOS dock |
| `WhiteSur` | The WhiteSur Big Sur shelf: near-opaque white glass (#f5f5f7, blur off, hairline rim, soft shadow), 22px corners, 52px artwork, wave hover, no labels and no dividers | [WhiteSur](https://github.com/vinceliuice/WhiteSur-gtk-theme) |
| `Windows` | The Windows 11 taskbar, whose Start button opens the dock's anchored Start panel (`appsButtonAction: start`): full-width bottom panel, always visible, Start and apps centred together with the two-line clock and folders at the right, a slim bar (~50px at this UI scale) with 24px artwork and 42px buttons, no magnification and no labels, acrylic fill (#202020, blur through), a rounded hover wash, one pill per app (short and grey running, wider and accent-focused), no separate minimized tiles, and hover tooltips | The Windows 11 taskbar |

The same list is scriptable end to end — list it, save the look on screen under a chosen name, remove one by id:

```bash
omarchy-shell omadock presets                       # [{"id":"…","name":"…","active":true,"builtin":false}]
omarchy-shell omadock savePreset "Night"           # -> the new preset's id
omarchy-shell omadock deletePreset <id>             # -> ok | not found
```

A name that is already taken — by one of your presets or by a shipped look — falls back to `Preset 1`, `Preset 2` and so on, so the call still returns an id. When you save a copy of a shipped look under a name of your own, the row you saved is the one marked `active`; the shipped row answers only when no preset of yours matches the look on screen and its required setup also matches. Changing a required setup value clears that shipped row's active mark without undoing your adjustment.

<p align="center"><sub>Two of the shipped looks, captured from the dock on an isolated headless output.</sub></p>

<div align="center">
  <a href="assets/showcase-macos.png"><img src="assets/showcase-macos.png" width="1000" alt="The macOS preset's hover callout above the magnified YouTube Music icon, with the chip measured 6 px above the drawn artwork" /></a>
  <br />
  <sub><b>The macOS callout.</b> The Dock draws its own chip — #2b2b2b at 82%, fixed #f5f5f5 ink, 13 px system sans — 6 px above the magnified art.</sub>
</div>

<div align="center">
  <a href="assets/showcase-windows.png"><img src="assets/showcase-windows.png" width="1000" alt="The Windows preset's two-column Start panel anchored over the taskbar's Start button, with its 406 × 560 size and 6 px gap annotated" /></a>
  <br />
  <sub><b>The Windows taskbar.</b> A full-width 48 px bar; Start opens the Dock's own two-column panel, anchored 6 px above the card.</sub>
</div>

## Controls Reference

| Gesture / Trigger | Target | Action Executed |
| :--- | :--- | :--- |
| **Left Click** | ❖ Omarchy Logo | Opens Omarchy Application Launcher |
| **Right Click** | ❖ Omarchy Logo | Opens omadock Preferences Menu |
| **Middle Click** | ❖ Omarchy Logo | Spawns default terminal emulator |
| **Left Click** | Application Icon | Launches app / focuses / restores window |
| **Middle Click** | Application Icon | Launches a **new instance** of the application |
| **Scroll Wheel** | Application Icon / App Group | Flips through the windows the tooltip previews; a click focuses the chosen one |
| **Right Click** | Application Icon | Context menu (Window list, Desktop Actions, Pin, Close) |
| **Left Click** | Folder Stack | Toggles recent-files popover |
| **Right Click** | Folder Stack | Folder options (Open in File Manager, Unpin) |
| **Left Click** | Preview Tile | Restores window to current workspace |
| **Right Click** | Preview Tile | Restore Here / Restore to Original / Close |
| **Drag & Drop** | Pinned Icon | Reorders pinned application position live |
| **Drag & Drop** | Running App | Drag into pinned section to pin live |
| **Drag & Drop** | Dock App Icon | Drag onto another pinned app to create a folder |
| **Left Click** | App Group Folder | Toggles folder popover tray |
| **Right Click** | App Group Folder | Context menu (Rename, Ungroup, Set Columns) |
| **Drag & Drop** | App in Folder | Drag out onto dock to extract / unpin |
| **Left Click** | Removable Drive | Opens drive mountpoint in default file manager |
| **Right Click** | Removable Drive | Context menu to safely eject and unmount |
| **Bottom Edge Hover** | Screen Edge | Reveals autohidden dock instantly |

---

## Configuration Reference

Settings persist in `~/.config/omarchy/omadock.json` and are editable live:

<details open>
<summary><b>View Annotated Configuration Schema</b></summary>
<br />

```json
{
  "alignment": "center",
  "autohide": true,
  "intelligentAutohide": true,
  "showRemovableDrives": true,
  "warnUnsafeRemoval": true,
  "minimizeMode": "active",
  "clickToMinimize": true,
  "showMinimizedTiles": true,
  "opacity": 1.0,
  "shape": "rounded",
  "cornerRadius": -1,
  "bgColor": "theme",
  "showBackground": true,
  "showShadow": true,
  "showBorder": true,
  "borderOpacity": "theme",
  "groupStyle": "rounded",
  "itemSpacing": 4,
  "splitSections": false,
  "sectionSpacing": 18,
  "dividerGeometry": "classic",
  "dividerHeight": 70,
  "dividerStyle": "simple",
  "dividerWidth": 1.5,
  "dividerOpacity": 0.4,
  "iconSize": 0,
  "hoverEffect": "zoom",
  "keepPointer": true,
  "animations": "full",
  "wheelStepDelay": 150,
  "iconHoverReveal": false,
  "labelMode": "off",
  "labelKind": "all",
  "labelFont": "theme",
  "labelSize": "medium",
  "labelWeight": "medium",
  "labelColor": "auto",
  "labelBackground": "none",
  "labelShape": "dock",
  "labelChip": "dock",
  "labelIndicators": "before",
  "labelPlateHeight": "icon",
  "labelReveal": "slide",
  "labelEffect": "none",
  "labelMaxWidth": 140,
  "labelNames": {},
  "showAppsButton": true,
  "showTooltips": true,
  "advancedTooltips": true,
  "launchBounce": true,
  "showUrgentHint": true,
  "urgentOnNotification": true,
  "showNotificationBadges": true,
  "badgeStyle": "count",
  "badgePosition": "top-right",
  "badgeColor": "accent",
  "urgentSound": true,
  "urgentSoundName": "bell",
  "folderColor": "theme",
  "revealDelay": 160,
  "hideDelay": 550,
  "revealArea": "dock",
  "tooltipDelay": 450,
  "pinnedFolders": [
    { "path": "~/Downloads", "name": "Downloads", "icon": "folder-download" }
  ],
  "appGroups": [
    { "id": "browsers", "name": "browsers", "apps": ["google-chrome", "brave-browser", "chromium", "firefox", "zen-browser"] }
  ]
}
```

</details>

<br />

| Key | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `alignment` | `string` | `"center"` | Dock placement along screen edge: `"center"`, `"left"`, `"right"`, `"spread"` (apps left, folders and drives right; panel layout or `splitSections` only), `"taskbar"` (Start and apps centred together, clock and folders right; panel layout only). |
| `layout` | `string` | `"dock"` | `"dock"` floats above the edge; `"panel"` spans the full width on the bottom edge. |
| `screen` | `string` | first monitor | Monitor for the single dock (e.g. `"DP-3"`). With `multiMonitor`, the dock on this monitor plays alert sounds. |
| `multiMonitor` | `bool` | `false` | Runs one dock on every connected monitor. |
| `perMonitorApps` | `bool` | `true` | With `multiMonitor`, each dock lists only the windows on its own monitor. |
| `autohide` | `bool` | `true` | Enables dock autohiding on hover exit. |
| `intelligentAutohide` | `bool` | `true` | Hides dock only when windows overlap its bounding box (AABB). |
| `floatingDock` | `string` | `"hide-omarchy"` | Omarchy 4.5+, which shows its own dock on floating workspaces (Super+L): `"hide-omarchy"` switches it off (`omarchy plugin disable omarchy.dock`), `"hide-omadock"` switches it on and hides OmaDock on floating workspaces, `"both"` leaves it alone. Settings → Position & visibility → Advanced visibility → Floating workspaces. |
| `showRemovableDrives` | `bool` | `true` | Auto-detect and display removable USB thumb drives and storage. |
| `warnUnsafeRemoval` | `bool` | `true` | Notify when a drive is pulled out while still mounted (it was not ejected first). |
| `appGroups` | `array` | `[]` | App Folders / Groups configuration (name, custom icon, app ID list). |
| `groupStyle` | `string` | `"rounded"` | Group tile frame: `"rounded"` (softly rounded rim), `"square"` (rim without rounding) or `"none"` (icons only). |
| `groupIconEffects` | `string` | `"theme"` | Icons in an opened group: `"theme"` follows `iconStyle`, `"none"` keeps them original. The tile on the dock always follows `iconStyle`. |
| `minimizeMode` | `string` | `"active"` | `"active"` (FIFO single), `"all"` (batch group), `"off"` (disabled). |
| `clickToMinimize` | `bool` | derived | Legacy mirror of `minimizeMode !== "off"` for older configs; set `minimizeMode` instead. |
| `showMinimizedTiles` | `bool` | `true` | Displays live screencopy preview tiles for parked windows. |
| `opacity` | `number \| str` | `1.0` | Background opacity: `"theme"`, `1.0`, `0.80`, `0.65`, `0.35`, `0.0`. |
| `shape` | `string` | `"rounded"` | Dock geometry: `"rounded"`, `"round"` (pill), `"square"`, `"theme"`. |
| `cornerRadius` | `number` | `-1` | `-1` follows the shape's natural radius; `≥ 0` pins a pixel radius. |
| `indicatorShape` | `string` | `"theme"` | Dots and bars under icons: `"theme"` (follows `shape`), `"rounded"` or `"square"`. |
| `bgColor` | `string` | `"theme"` | `"theme"`, `"none"`, or custom hex string (`"#1e1e2e"`). |
| `showBackground` | `bool` | `true` | Draws the dock's background fill. `false` leaves the icons floating. |
| `showShadow` | `bool` | `true` | Draws the soft drop shadow under the dock. |
| `showBorder` | `bool` | `true` | Draws the rim around the dock. |
| `borderWidth` | `number` | `1.5` | Rim width in pixels, `1`–`6`. |
| `bgFill` | `string` | `"solid"` | Background fill: `"solid"` (`bgColor`) or `"gradient"`. |
| `gradientPreset` | `string` | `"theme"` | Gradient palette: `"theme"` (accent plus two theme palette colours) or `aurora`, `sunset`, `ocean`, `forest`, `rose`, `lavender`, `ember`, `citrus`, `mono`. |
| `gradientStrength` | `number` | `0.6` | How strongly the gradient colours cover the theme background, `0`–`1`. |
| `grain` | `number` | `0` | Film grain over the background, `0` (off) – `1`. |
| `shadowStrength` | `number` | `0.4` | Shadow opacity, `0.0`–`1.0`. |
| `blur` | `string` | `"system"` | Blur behind the dock: `"system"` (your Hyprland layer rules decide), `"on"` or `"off"` (a runtime layer rule overrides them). |
| `blurSize` | `int` | unset | With `blur: "on"`, Hyprland's blur size `1`–`20`. Hyprland has one blur size for everything, so this applies globally; the previous value (`systemBlurSize`, recorded automatically) comes back when blur leaves `"on"`. |
| `iconStyle` | `string` | `"original"` | `"original"`, `"mono"` (one theme colour, shading kept), `"pixel"` (coarse grid, unsmoothed) or `"dots"` (dithered dot matrix). |
| `iconTint` | `string` | `"text"` | Colour for `mono` and `dots`: the dock's `"text"` colour, the theme `"accent"`, or `"bw"` (near black or near white, whichever contrasts more with the background). Text and accent are lightened or darkened when they would not stand out from the background. |
| `iconGrid` | `int` | `16` | Pixels / dots across an icon for `pixel` and `dots` (`8`–`32`). The pixel style snaps its cells to whole even device pixels and coarsens the grid to fit. |
| `iconContrast` | `number` | `0` | `mono` / `dots`: adaptive contrast `0`–`1`, stretched around each icon's own average; high values flatten icons to a simple shape. |
| `iconStrength` | `number` | `1` | `mono` / `dots`: how much of the effect covers the original icon, `0`–`1`. |
| `iconHoverOriginal` | `bool` | `false` | With an icon style on, the hovered icon (dock, group tiles, an opened group) shows as shipped. |
| `iconHoverReveal` | `bool` | `false` | With `iconHoverOriginal`, hover dissolves the original icon back in as a dithered reveal instead of a hard switch. |
| `labelMode` | `string` | `"off"` | Name labels beside the icons: `"off"`, `"always"` or `"hover"`. Older `showLabels` / `labelPlacement` / `labelContrast` keys are read once and replaced. |
| `labelKind` | `string` | `"all"` | Which items carry a name label: `"all"`, `"apps"`, `"groups"` or `"folders"`. |
| `labelFont` | `string` | `"theme"` | `"theme"`, `"sans"` or `"pixel"` (bundled Silkscreen). |
| `labelSize` | `string` | `"medium"` | `"small"`, `"medium"` or `"large"`. |
| `labelWeight` | `string` | `"medium"` | `"regular"`, `"medium"` or `"bold"` (ignored by the pixel font). |
| `labelColor` | `string` | `"auto"` | `"auto"` (black or white for what is behind the icons), `"theme"` or `"accent"`. |
| `labelBackground` | `string` | `"none"` | `"none"`, `"pill"` (behind the name) or `"plate"` (behind icon and name). |
| `labelShape` | `string` | `"dock"` | Background corners: `"dock"` (the dock's own corner ratio), `"pill"` (round ends), `"rounded"` or `"square"` (on plates: square between them, the panel's radius less the gap on its edges). A stored `"nested"` reads as `"square"`. |
| `labelChip` | `string` | `"dock"` | The hover name's presentation: `"dock"` (this dock's own chip over the bar) or `"macos"` (the Dock's callout, anchored 6px above the magnified icon). A look key, so only the macOS preset sets it; it stays unless another look or the file changes it. |
| `labelIndicators` | `string` | `"before"` | Window marks on always-on plates: `"before"` the icon, `"after"` the name (an upright column), or `"under"` the icon. |
| `labelPlateHeight` | `string` | `"icon"` | Always-on plates: `"icon"` (around the icon) or `"dock"` (the dock's full height, one gap from its edges). |
| `labelReveal` | `string` | `"slide"` | How a name appears: `"slide"`, `"typewriter"` or `"scramble"`. |
| `labelEffect` | `string` | `"none"` | `"none"`, `"glow"` or `"outline"`. |
| `labelMaxWidth` | `int` | `140` | Longest label in px (80–240) before the name is shortened. |
| `labelNames` | `object` | `{}` | Per-app label text, `{ "appId": "Name" }` (up to 200 entries, 40 characters each). |
| `keepPointer` | `bool` | `true` | Focusing a window from the dock keeps the pointer where it is instead of warping it to the window centre. |
| `appsButtonAction` | `string` | `"menu"` | What the Omarchy button opens: `"menu"` (the Omarchy menu), `"start"` (the dock's own Start panel: every installed app, alphabetically, anchored over the button with the dock's popup material - the Windows taskbar's), or, on Omarchy 4.5+, `"grid"`: Omarchy's own app grid (search, keyboard, Keep in dock), from which an app dragged onto the dock is pinned where it is dropped. Shipped looks pin their own action (Windows `start`, the rest `menu`) so a value saved on another machine cannot pick a different surface. Settings → Organize dock → Omarchy button opens. |
| `animations` | `string` | `"full"` | How the dock moves: `"full"` (items, dividers, popups, marks and the badge ease in and out), `"reduced"` (short fades only: no movement, bounces or label typing) or `"off"` (everything changes at once). Settings → Look → Animations. |
| `folderColor` | `string` | `"theme"` | `"theme"`, `"symbolic"`, `"white"`, `"black"`, `"Yaru-blue"`, etc. |
| `hoverEffect` | `string` | `"zoom"` | Hover mode: magnification `"zoom"` or `"wave"`; effects `"lift"`, `"glow"`, `"glitch"` (shaders); or `"off"`. |
| `dividerGeometry` | `string` | `"classic"` | Section divider length: `"classic"` keeps the original short lines; `"long"` uses the adjustable `dividerHeight` share. |
| `showNotificationBadges` | `bool` | `true` | Count matching notifications on dock icons and folder tiles (not unread messages); sticky until the app is focused, across shell restarts. |
| `badgeStyle` | `string` | `"count"` | Badge shape: `"count"` pill with the number, or `"dot"`. |
| `badgePosition` | `string` | `"top-right"` | Corner of the icon the badge sits on: `"top-right"`, `"top-left"`, `"bottom-right"`, `"bottom-left"`. |
| `badgeColor` | `string` | `"accent"` | Badge colour: `"accent"`, `"urgent"` (red) or `"neutral"`. |
| `revealDelay` | `int` | `160` | Edge dwell time in milliseconds before unhiding (0–2000ms). |
| `hideDelay` | `int` | `550` | How long the dock stays after the pointer leaves it, in milliseconds (0–2000ms). |
| `revealArea` | `string` | `"dock"` | Where the pointer reveals a hidden dock: `"dock"` (the strip under the dock) or `"edge"` (the whole edge, leaving 48px corners free for hot corners). While an edge-revealed dock shows, the bottom band as tall as the dock belongs to it, so the pointer can reach the card from anywhere along the edge. |
| `tooltipDelay` | `int` | `450` | Tooltip hover dwell delay in milliseconds (0–5000ms). |
| `wheelStepDelay` | `int` | `150` | Minimum milliseconds between accepted wheel steps while browsing an app's windows (0–1000ms). |
| `splitSections` | `bool` | `false` | Splits pinned apps, running apps and folders into separate sections divided by the `divider*` settings. |
| `sectionSpacing` | `number` | `18` | Gap between sections in pixels (0–48px). |

---

## Translations

On **Omarchy 4.5+** the dock speaks the language picked under **Setup → Language** (or `omarchy language <code>`) and switches with it live, no restart. It ships **English** and **Polish**. On Omarchy 4.0 there is no language mechanism, so the dock stays in English; it has no language setting of its own on purpose.

### How it works

- `components/strings/Tr.qml` creates Omarchy's `Commons.Translations` by name, pointed at `i18n/`. A shell without it (4.0) just gets the English text every call carries.
- Catalogs are flat JSON files in `i18n/`, one per Omarchy language code: `en.json`, `pl.json`, and so on (`de`, `pt-BR`, `zh-CN`, …; the list is in `$OMARCHY_PATH/default/i18n/locales.json`). A string missing from a catalog falls back to its base language (`pt-BR` to `pt`), then to English, so a partial translation works.
- A value is a string, or an object of plural forms keyed by CLDR category for strings that count: `{ "one": "%1 aplikacja", "few": "%1 aplikacje", "many": "%1 aplikacji", "other": "%1 aplikacji" }`. `%1`, `%2` are filled in by the code and must stay.

### Adding a language

1. Copy `i18n/en.json` to `i18n/<code>.json` (the code Omarchy uses for that language).
2. Translate the values; leave the keys, the `%N` placeholders, and anything you do not want to translate yet (delete such lines rather than leaving English in them). For counted strings, give the plural forms your language needs, always including `other`.
3. Use the terms Omarchy's own catalog uses (`$OMARCHY_PATH/default/i18n/<code>/shell.json`) so the dock reads like the rest of the shell.
4. Check it: `node --test tests/unit/i18n.test.mjs` (keys and placeholders match English), then `omarchy language <code>` and look through the settings panel and the menus.

### Adding or changing strings

- In QML: `Tr.t("menu.unpin", "Unpin from Dock")`, with `.arg()` for placeholders, or `Tr.tn("menu.groupApps", n, n === 1 ? "%1 App" : "%1 Apps").arg(n)` for counts. Import it with `import "strings"` (from `components/`) or `import "../strings"`.
- Settings rows with a `key` translate themselves (`setting.<key>.label`, `.hint`, `.option.<value>`), and `SectionLabel { title: "…" }` too (`section.<slug>`). Only a row whose text changes at run time needs explicit `Tr.t` calls.
- JS modules cannot see `Tr`: pass the translator in (see `DockTasks.chipLabel`).
- Then run `python3 tests/static/i18n-en.py` to add the new English entries to `i18n/en.json` (CI runs it with `--check`), and add the translations to the other catalogs.

## IPC & Keyboard Shortcuts

omadock registers IPC commands callable directly by Quickshell.

### Automated Setup (Recommended)
Run the bundled keybinding helper script to automatically configure all shortcuts:
```bash
~/.config/omarchy/plugins/omadock/scripts/bind-keys.sh
```

### Manual Setup
Add these keybinds to `~/.config/hypr/bindings.lua`:

```lua
-- Toggle Dock Visibility
o.bind("SUPER + D", "Toggle omadock", "exec qs -p /usr/share/omarchy/shell ipc call omadock toggleVisibility")

-- Minimize currently focused window to omadock
o.bind("SUPER + M", "Minimize focused window", "exec qs -p /usr/share/omarchy/shell ipc call omadock minimizeActive")

-- Restore longest-parked window (FIFO)
hl.unbind("SUPER + SHIFT + M")
o.bind("SUPER + SHIFT + M", "Restore oldest minimized", "exec qs -p /usr/share/omarchy/shell ipc call omadock restoreLast")
```

Additional IPC methods available:
- `apps`: Toggle Omarchy's native app grid on Omarchy 4.5+, with the Omarchy menu as a fallback when the grid is unavailable. This is independent of the dock button's menu/start/grid preference.
- `reveal`: Force dock to slide into view.
- `hide`: Force dock to slide out of view.
- `setAlignment("center" | "left" | "right" | "spread" | "taskbar")`: Change dock alignment dynamically.
- `setLayout("dock" | "panel")`: Switch between the floating dock and the full-width panel.
- `setPosition("bottom" | "top" | "left" | "right")`: Change dock edge position.
- `openSettings`: Open the settings panel on the focused monitor's dock.
- `openSettingsPage("presets" | "appearance" | "placement" | "behavior" | "folders" | "about")`: Open a category. Legacy `"icons"`, `"labels"` and `"motion"` map to Look; `"groups"` maps to Organize dock and `"supporters"` to About.
- `closeSettings`: Close the settings panel.
- `applyPreset("<name>")`: Apply a saved appearance preset by name; returns `ok` or `not found`.
- `presets()`: JSON list of every preset the dock holds — the shipped looks and the saved ones — each with `active` set on the one the look on screen matches, and `builtin: true` on a look that ships with the dock.
- `savePreset("<name>")`: Save the look the dock has right now as a preset; returns its id, or an empty string when six are already saved. Shipped looks do not count against those six.
- `deletePreset("<id>")`: Remove one saved preset; returns `ok` or `not found` (a shipped look is never removable).

> [!NOTE]
> The `-p /usr/share/omarchy/shell` flag is mandatory to target the active Omarchy system shell instance.

On Omarchy 4.5+, the default Apps shortcut (`Super+Alt+Space`) calls the native dock. If OmaDock replaces that dock, preserve the shortcut by adding this override to `~/.config/hypr/bindings.lua`:

```lua
o.rebind("SUPER + ALT + SPACE", "Apps", "omarchy-shell omadock apps")
```

This replaces the existing Apps binding; remove the override when returning to the native dock. OmaDock keeps its own IPC target and does not claim `omarchy.dock`, so both docks can still be enabled together.

---

## FAQ

<details>
<summary><b>Where are minimized windows stored?</b></summary>
<br />
Windows are placed onto Hyprland's hidden <code>special:minimized</code> workspace. omadock remembers their origin workspace so you can restore them instantly to where they belong.
</details>

<details>
<summary><b>How do I pin or unpin applications?</b></summary>
<br />
Right-click any running application icon and click <b>Pin to Dock</b>. Pinned applications are stored in <code>~/.config/omarchy/dock.json</code>. You can drag and drop icons along the dock to reorder them live.
</details>

<details>
<summary><b>How do I make the dock completely transparent?</b></summary>
<br />
Right-click the Omarchy logo → <b>Appearance</b> → <b>Background Opacity</b> → <b>Transparent (0%)</b>. The dock renders a clean specular border around the active icons.
</details>

<details>
<summary><b>How do I reload after manual JSON edits?</b></summary>
<br />
Run <code>omarchy restart shell</code> in your terminal to instantly reload the Quickshell engine.
</details>

---

## Diagnostics & Verification

Every pull request runs the test suites, a QML syntax gate, the security grep, the maintainability structure check (file-size cap and logic-module purity), a check that the compiled shaders match their sources and the manifest schema check in CI. Pull requests must target the `experimental` branch — `main` only receives verified release batches — and CI enforces the base branch.

```bash
# Validate manifest compliance against Omarchy's plugin contract (schemaVersion 1)
omarchy plugin validate ~/Projects/omadock

# Same manifest gate CI runs (a faithful mirror of the command above)
./tests/manifest-check.sh .

# Test suites (Node: model, perf, hardening, marks and DockModel behaviour; Python: script helpers, drop check, the QML rules and the CappedFileView read gate)
for f in DockModel.js DockLabels.js DockLayout.js DockMarks.js DockMarkGeometry.js DockPresets.js DockIcons.js DockOutput.js DockMotion.js DockKeys.js DockFit.js; do node --check "$f"; done
node --test tests/unit/*.test.js tests/unit/*.test.mjs
python3 -m unittest discover -s tests/unit -p 'test_*.py'

# Load-time smoke test (probes the running shell)
./tests/smoke-test.sh

# Live checks that never touch this desktop: they run the plugin's own
# DockHost.qml in a SECOND Quickshell instance - the tests table below says what
# that harness is and does, once. Each suite's own header lists what it covers,
# and each covers a surface the running dock cannot show (it executes the code
# it loaded). PROBE_CFG_SRC=<file> copies another config in, e.g. a
# fresh-install one; PROBE_BODY=<file> replaces the body of the probe's
# ShellRoot with a fixture that reaches inside the dock
./tests/live/presets.sh

# A session must leave nothing behind: three fresh probe sessions are started
# and stopped, then their helpers and scratch directories are counted. A dock
# spawns helpers through Process and they do not exit with the shell - the
# harness used to leak one per session (80 had accumulated on this desktop)
./tests/live/teardown.sh

# The label shortening survives its own metrics being destroyed: a real dock
# label's two TextMetrics are destroyed from outside and reshorten() is called
# (this is the fault logged at DockLabel.qml:97 in the wild)
./tests/live/label-metrics.sh

# Live checks against the RUNNING dock on this desktop - INTRUSIVE. They write
# the live omadock.json in place (backing it up and restoring it) and they
# drive the code the running dock loaded, not this tree: the launcher sets
# QS_DISABLE_FILE_WATCHER=1, so a change to these files only reaches them after
# a restart. Keep them for what a second instance cannot show - real window
# geometry, the marks on screen, the settings overlay's own state. Prefer the
# suite above for anything else
./tests/live/ipc-roundtrip.sh   # opens the full-screen settings overlay
./tests/live/layout.sh          # rewrites layout/alignment in the live config
./tests/live/config-fuzz.sh     # writes malformed configs over the live file

# Live check of the running marks: opens its own windows with a terminal
# emulator this desktop is not already showing, screenshots the dock and
# measures the ink of each mark against the centre line of the icon it
# belongs to (exit 2: nothing was measured - a skip is never a pass)
./tests/live/indicators.sh

# Live check of the tiling-place bookkeeping: opens its own windows on a
# borrowed workspace, parks and restores them through the dock's IPC, and
# closes exactly those on the way out
./tests/live/place-restore.sh

# Performance: CPU, RAM and VRAM in fixed scenarios, dock on/off cost,
# comparisons and long soak runs (see tests/bench/README.md)
python3 tests/bench/bench.py run
python3 tests/bench/bench.py soak --minutes 120

# Inspect live compositor journal logs
journalctl --user -xeu omarchy-shell -n 50 --no-pager

# Smoke test IPC integration
qs -p /usr/share/omarchy/shell ipc call omadock minimizeActive
qs -p /usr/share/omarchy/shell ipc call omadock restoreLast
```

---

## Repository Layout

| Path | What it is |
| :--- | :--- |
| `Dock.qml` | The dock itself: model refresh, windows, popups, badges, settings state. |
| `DockHost.qml` | Overlay entry point declared by `manifest.json`. |
| `DockModel.js` | Pure model logic and every safety bound (parsing caps, identity resolution). |
| `components/` | QML UI components (dock items, popups, tooltips, shaders) and `SettingsPanel.qml`, the settings shell (sidebar, search, page assembly). |
| `components/settings/` | The settings module: concern-based components composed into six categories, plus the shared row family (`SettingRow`, `SwitchRow`, `ChoiceRow`, `SliderRow`, `Swatch`, `SectionLabel`) and `SettingsSection` disclosure. Components wire `root` (the Dock) into rows; the panel owns search-jump state and registers rows by their `key`. |
| `components/strings/` | `Tr`, the translation singleton (Omarchy 4.5's `Commons.Translations`, created by name). |
| `i18n/` | Translation catalogs, one JSON file per language code; `en.json` holds every key (see [Translations](#translations)). |
| `scripts/` | Python helpers (folder/drive scans, notification watcher, keybinding setup) plus `bind-keys.sh`. |
| `shaders/` | Hover/icon-style fragment shaders with precompiled `.qsb` bundles. |
| `tests/unit/` | Node and Python unit suites — what CI runs on every PR. |
| `tests/` | `smoke-test.sh` (live-shell probe) and `manifest-check.sh` (CI manifest gate). |
| `tests/live/` | Live suites. `probe.sh` is the harness: a second Quickshell instance running this tree's `DockHost.qml` against a byte-copy of the config under a redirected HOME, off screen (autohide, `exclusiveZone: 0`), re-checking the owner's config md5 and shell PID at exit - and `probe_start` returns only once the dock has applied the config copy, so a suite's first read never races the load. Nothing is restarted and nothing is clicked. `presets.sh`, `teardown.sh` (a session leaves no process or directory behind) and `label-metrics.sh` (the shortening search survives its metrics being destroyed, via `PROBE_BODY`) run on it and are the non-intrusive ones; `presets.sh` gets a headless output from `headless.sh` because applying the Windows look switches on an always-visible panel. `bash tests/live/preset-contracts.sh` uses that same isolation to smoke-test all shipped transitions, setup-aware active marks, saved-look compatibility, and actual Start/app centering with Start shown or hidden. `bash tests/live/settings-navigation.sh` opens the real settings panel on a headless output without a keyboard grab and sends in-process Qt key events (requires the Qt development toolchain, QtTest and a C++ compiler); it checks six categories, all 88 indexed targets, prerequisite navigation without config writes, keyboard edits and disclosure reset. `ipc-roundtrip.sh`, `layout.sh` and `config-fuzz.sh` are marked INTRUSIVE because they drive the dock on this desktop and write the live config (see the note at the top of each). |
| `assets/` | README imagery. |
| `.github/workflows/ci.yml` | CI: test suites, QML syntax gate, manifest schema. |

---

## Sponsoring OmaDock

OmaDock is free, open source, and built with care for the Omarchy Linux desktop.

If OmaDock earns a place in your daily workflow, [**sponsoring development on GitHub**](https://github.com/sponsors/thepathless) or pledging feature bounties on [**Polar.sh**](https://polar.sh/thepathless) helps fund Linux hardware testing devices and ongoing maintenance. Every supporter is honored on the [**Supporters & Contributors Wall**](SPONSORS.md).

---

## License

Distributed under the **MIT License**.  
Copyright © 2026 **[thepathless](https://github.com/thepathless)**.

The pixel label font is [Silkscreen](https://fonts.google.com/specimen/Silkscreen) by Jason Kottke (The Silkscreen Project Authors), SIL Open Font License 1.1 — see `fonts/OFL.txt`.

---

## Changelog

Full release notes, historical changelogs, and upgrade guides across all versions are available on [**GitHub Releases**](https://github.com/thepathless/omadock/releases).

### v4.15.2 — 2026-11-30

The click gate now takes its edge click with the hover callout open — and records that the callout was never what blocked it.

- **The callout passes clicks through, and a unit gate now says so** — `TooltipWindow` carries an empty input region (`mask: Region {}`), so a press on the macOS callout travels to the dock beneath it. `tests/unit/test_tooltip_input.py` pins that empty region and the callout's art-derived gap, so the chip cannot quietly become an input surface later.
- **`tests/live/click-edge.sh` runs with tooltips on** — the gate no longer switches them off. It waits for the icon index to land and for the callout itself to be up, then clicks the magnified icon's top edge twice with the chip over it; both clicks launch the app. The negative control is a click on the callout, 10 px above the drawn art: it opens nothing and leaves the wave at full size, which is what a pass-through surface looks like.
- **Why it used to read as a swallowed click** — with a cold icon index the row relays out once about four seconds in, so a hovering pointer ends up over a different tile, the wave collapses, and a correct click lands on nothing. The suite now waits for that relayout instead of reporting it as a hover or tooltip fault.
- **No product change** — the dock's runtime files are byte-identical to v4.15.1; this release carries the tests and the documentation of what they measure.
- Verified: 339 Node + 174 Python unit tests, `node --check` ×19, `qmllint` 0 errors, structure/security/i18n(461 keys)/shaders/manifest/plugin gates, `smoke-test.sh` PASSED, and live `click-edge` PASSED with the macOS callout open on a headless output, with the gate failing as designed on a tree whose art rise is zeroed.

### v4.15.1 — 2026-11-30

One geometry rule behind the hover, the click and the callout — and two live suites that keep it honest.

- **One owner for where an icon is drawn** — the window's input mask, each tile's click area and the macOS callout's gap each carried their own copy of "how far the magnified art rises". `DockStyleLogic.artBox` now returns the artwork's height, bottom lift, top edge and rise for a scale and a slot, and every one of them reads it, so the mask, the hover region, the click area and the tooltip anchor cannot drift apart. No visible value changed: the callout still lands 6.2 px above the drawn icon on app, group and folder tiles at 1.6×.
- **The arrival ease is measured, not felt** — `tests/live/wave-frame.sh` samples the dock's own `wavePresence` and the tile's magnification once per rendered frame while a real pointer arrives and leaves: the grow takes 127–133 ms over 9 frames and the recede 140–188 ms, both monotonic and holding after the crossing. It fails on a tree whose ease snaps or restarts.
- **Clicks at the icon's edge have a live gate** — `tests/live/click-edge.sh` clicks the visible top edge of a magnified icon with a real button and proves the launch through a synthetic app whose `Exec` writes a marker; a click 10 px above the drawn art must do nothing. It fails on a tree whose art rise is zeroed.
- Verified: 339 Node + 171 Python unit tests, `node --check` ×19, `qmllint` 0 errors, structure/security/i18n/shaders/manifest/plugin gates, `smoke-test.sh` PASSED, and live `wave-frame`, `click-edge`, `macos-tooltip`, `interactions` and `teardown` PASSED on a headless output with the owner's config, shell PID and monitor list unchanged.

### v4.15.0 — 2026-11-30

Five contributions land, the Dock's own arrival animation arrives, and a click works wherever the icon is drawn.

- **Every pixel of a magnified icon is clickable** — the wave draws the artwork upward out of its slot; at the macOS look's magnification the top ~18 px of a hovered icon sat outside the tile's click area, so a click there did nothing. The click area now grows with the artwork on app, group, folder, drive and Omarchy-button tiles, and the dock's input region reaches as high as the icon is drawn.
- **The magnification arrives the way the Dock's does** — touching the dock grows the row into the wave over 170 ms (90 ms with *Animations: Reduced*) instead of snapping to full size on the first motion event, and it eases back out from the last pointer reading. Following the pointer remains frame-paced, so the row does not trail the cursor.
- **Minimize-off clicks reach every window** — with *Click on app: focus only*, a click steps through the app's visible windows and then restores a parked one, and a single window is raised above anything floating over it, instead of the click doing nothing. ([#89](https://github.com/thepathless/omadock/issues/89), [#90](https://github.com/thepathless/omadock/issues/90) — thank you [@LordMelkor](https://github.com/LordMelkor).)
- **Hide delay and reveal area** — *Advanced visibility* gains a 0–2000 ms hide delay (550 ms default) and a reveal-area choice: the dock's own footprint, or the whole bottom edge with 48 px corner insets so hot corners keep working. ([#93](https://github.com/thepathless/omadock/pull/93) — thank you [@LordMelkor](https://github.com/LordMelkor).)
- **An unpinned app finds its name and icon** — a window whose class equals a desktop entry's `StartupWMClass` now resolves to that entry, so e.g. PrusaSlicer is named and drawn correctly without being pinned. ([#91](https://github.com/thepathless/omadock/pull/91) — thank you [@LordMelkor](https://github.com/LordMelkor).)
- **JetBrains Toolbox IDEs stay separate** — each IDE resolves through its own `StartupWMClass`, and the shared `jetbrains` vendor token no longer ties one pin, icon and name to every installed IDE. ([#94](https://github.com/thepathless/omadock/pull/94) — thank you [@CaioNazario](https://github.com/CaioNazario).)
- **The app grid draws the dock's artwork** — Omarchy's grid takes the dock's theme-first, size-first icon index, so apps no longer show a stretched 16 px PNG or another theme's artwork. ([#92](https://github.com/thepathless/omadock/pull/92) — thank you [@LordMelkor](https://github.com/LordMelkor).)
- **No more icon-index CPU spikes** — desktop-entry changes only refresh the app list, and the icon scan is cached and revalidated against the icon roots, so routine churn no longer starts a multi-second `find`/`awk` sweep at ~150% CPU. ([#96](https://github.com/thepathless/omadock/pull/96) — thank you [@ch-arslanahmad](https://github.com/ch-arslanahmad).)
- **Ready for the next Omarchy release candidate** — verified against Omarchy `v4.6.0-rc1`: the app-grid and app-library files it loads still exist and `AppLibrary.iconIndex` is still the property the grid reads, the plugin manifest contract is unchanged (`schemaVersion: 1`, `kinds`, relative existing entry points), and this release was built and tested on the RC's Qt 6.12 / Quickshell 0.3.2 stack.
- **Verification** — 339 Node + 169 Python unit tests, `node --check` on every root module, `qmllint` 0 errors, structure/security/i18n/manifest/plugin gates clean; live suites green: `macos-tooltip` (all three callouts 6.2 px above the drawn art at 1.600 hover scale), `autohide`, `presets`, `settings-navigation` (90 search targets), `interactions` and `teardown`. The owner's config is byte-identical and no probe process, headless output or scratch directory is left behind.

### v4.14.0 — 2026-11-13

Four contributions land together: pins that recognise their own windows, an unpin that removes the pin you can see, a dock that steps aside for the scratchpad, and the native Apps shortcut reaching OmaDock's grid.

- **A pinned web app owns its window** — a shortcut pinned by name now matches its window through the desktop entry's `StartupWMClass`, so a pinned Gmail tile is the running Gmail window instead of a duplicate tile beside it, and a window claimed that way is never also listed as a separate running app. ([#85](https://github.com/thepathless/omadock/pull/85) — thank you [@LordMelkor](https://github.com/LordMelkor).)
- **Unpinning removes the pin you are looking at** — the pin toggle compares pins by app identity rather than the exact id, so an app whose desktop entry has been renamed (`hermes` → `com.nousresearch.hermes`) unpins instead of appearing twice, and a pin list that already holds both spellings is cleaned up by a single unpin. ([#82](https://github.com/thepathless/omadock/pull/82) — thank you [@kingokeke](https://github.com/kingokeke).)
- **The dock steps aside for the scratchpad** — while a monitor shows the scratchpad, that monitor's dock leaves the screen, and it comes back when the scratchpad closes. The state is one owner reading Hyprland's own monitor object, never a copy of an event, so a lost event or a restarted compositor shows the dock instead of hiding it: every unknown, missing or malformed reading answers "not open". Proven live on a headless output, including a dock that starts with the scratchpad already open and therefore never sees the event at all. ([#80](https://github.com/thepathless/omadock/pull/80) — thank you [@WhoIsCalebBrown](https://github.com/WhoIsCalebBrown).)
- **Steam keeps its games apart** — the client and each game are separate identities by the game's number, so pinning a Steam shortcut no longer borrows the client's name or absorbs another game's window, and a running game with no desktop entry is named by its window title. ([#80](https://github.com/thepathless/omadock/pull/80).)
- **The native Apps shortcut reaches OmaDock** — a new `apps` IPC method toggles Omarchy's app grid independently of the dock button's menu/start/grid preference, falls back to the Omarchy menu where the grid is not installed, and the README documents the `o.rebind("SUPER + ALT + SPACE", "Apps", "omarchy-shell omadock apps")` override so the shortcut keeps working when OmaDock replaces the native dock. ([#83](https://github.com/thepathless/omadock/pull/83) — thank you [@LordMelkor](https://github.com/LordMelkor).)
- **Nothing else moved** — two behaviour changes that came along with the contributions were removed before release: the hover-preview frame keeps the aspect adoption shipped in v4.9.1, and hover tooltips keep the v4.13.2 lifecycle. Previews, tooltips and group cells behave exactly as they did in v4.13.2.
- **A folder is its icon again** — with *Show background* off, a pinned folder tile drew the translucent contrast frame v4.13.0 gave it, which reads as a stray rectangle around the artwork. The frame is gone; the app-group tile keeps its own, because a 2×2 mini grid needs a plate.
- **A theme's own artwork behind a symlink counts** — the dock's icon index listed each size directory with `find`, which does not follow a link, so WhiteSur-dark (whose `apps/scalable` is WhiteSur's) contributed none of its scalable app icons and names it does not ship at 22/16 px fell to inherited themes. The index follows links now, and the icon-theme helper's "is this theme installed" test does the same, so such a theme is listed and applicable instead of hidden.
- **Picking an icon theme keeps the rest of `kdeglobals`** — `apply` promises to preserve every key it does not own, but its rewrite dropped every `Theme=` line and wrote one under `[Icons]`. Only a `Theme=` inside `[Icons]` is replaced now.
- **Verification** — 321 Node + 154 Python unit tests, `node --check` on every root module, `qmllint` 0 errors, structure, security, manifest and plugin gates clean; **all seventeen live suites run against this tree, sixteen green** — `apps-menu` (the panel anchored over the apps button, its 6px gap, all four close paths), `scratchpad` (the dock's layer unmaps under the special workspace, returns when it closes, and stays away after a restart under the open scratchpad), `interactions`, `presets`, `indicators`, `autohide`, `preset-contracts`, `settings-navigation`, `theme-rescan`, `tasks`, `label-metrics`, `layout`, `place-restore`, `ipc-roundtrip`, `config-fuzz` and `teardown`. The red one, `macos-tooltip`, fails the same 12 assertions on `main`'s own v4.13.2: on Hyprland 0.56.2 the probe's layer surface never receives a pointer enter, measured with the cursor provably on the icon's centre. The owner's config is byte-identical and no probe process, headless output or scratch directory was left. `Dock.qml` stays at its 2 378-line ceiling; the pin list moved to `DockPins.js` so `DockModel.js` fell from 1 326 lines to 1 284 (its ceiling follows it down), and the StartupWMClass rule in `DockModel.js` is a named decision rather than a one-line cache write, shown equivalent to the previous code on 39 model scenarios and 1 083 pin/window/class comparisons.

### v4.13.2 — 2026-11-01

The proof the previous patch published is now real, and three narrow gaps it left are closed. No feature or default changes.

- **The group-cycle check passes on a per-monitor dock** — `tests/live/interactions.sh` now sets its own premise (`perMonitorApps: false`, original icon style) instead of inheriting the owner's config. A probe dock pinned to an empty headless output otherwise filtered every window out, so the step that removes a group and re-creates one from running apps could never see its running app; it now observes both transitions on the probe's own model. The check still fails when `refreshDock()` is removed, measured against a copy of the tree.
- **The symbolic folder look shares the broken-icon fallback** — `DockFolderItem`'s symbolic art now draws `DockIconArt.settledSource` instead of its own raw source. One owner settles the decode and substitutes `application-x-executable` when it fails, and the folder tile logs no second `Error decoding` line. A live step pins a zero-byte `*-symbolic.svg` and reads the drawn source and its decode status.
- **A spelling cannot keep a dead popup open** — `DockFolderLogic.toggleFolderPin` normalises `~/…` and absolute paths on both sides before closing the stack, so pinning `~/Downloads` and unpinning `/home/…/Downloads` no longer leaves the popup floating. A live step pins, opens and unpins through the two spellings.
- **The v4.13.1 verification note is corrected** — its release page claimed the live `interactions` suite passed the group cycle, which did not reproduce on the promoted tree. The v4.13.1 section below and the GitHub release now say what was actually observed, and this tag carries the green run.
- **Verification** — 300 Node + 149 Python unit tests, `qmllint` 0 errors, structure, security, i18n, manifest and plugin gates clean; live `interactions` (both icon fallbacks, the unreadable folder, both group transitions, both unpin spellings), `presets`, `label-metrics`, `indicators`, `ipc-roundtrip` and `teardown` pass, with the owner's config byte-identical and no probe process, headless output or scratch directory left. `Dock.qml` stays at its 2 378-line ceiling.

### v4.13.1 — 2026-11-01

Four corrections, plus the harness assumptions that kept them out of sight. No feature or default changes.

- **An unreadable folder is not an empty one** — `scripts/list-folder.py` now reports `"failed": true` when a path is missing or cannot be opened, and `Dock.qml` carries it into `activeStackFailed`. The stack says **Folder could not be read** instead of drawing an empty list. The scanner used to swallow `OSError` and return `count: 0`, which is exactly what a genuinely empty folder returns; the tests only ever listed readable folders, so the two cases were one.
- **A broken icon still gets a tile** — `DockIconArt` records a source that failed to decode and draws the generic `application-x-executable` icon instead of a blank slot; changing the source clears the failure. Every folder in the interactions suite had a decodable icon, so a zero-byte SVG was never put on a tile. The symbolic folder look followed in v4.13.2.
- **Creating or removing a group rebuilds the model** — `DockGroupsLogic.createAppGroupFromRunning` and `removeAppGroup` now call `refreshDock()`, so a running app moves into the new group immediately and returns to the running row as soon as its group is removed. The tests checked the config, not the rendered row, so a stale model still looked correct on disk.
- **Unpinning a folder closes its stack** — `DockFolderLogic.toggleFolderPin` closes the open stack when its anchor tile is removed, so no popup floats over nothing and keeps the dock visible. The suite had no case where the folder behind an open stack was unpinned.

**Harness corrections.** `tests/live/indicators.sh` had assumed the configured flat card survived the look's material and that running marks sat in the item's bottom band: the owner's macOS look lifts the card to #808181 (`surfaceLift: 0.53`, `surfaceStability: 0.87`) and `indicatorInset: 4` puts the marks at the card edge, so its contrast cut and crop missed both. It now resets the material and inset and reads its baseline after autohide reveals the dock; all four shapes pass at 0.5 px. `tests/live/tasks.sh` pins a fixture app when every running app is grouped, `tests/live/ipc-roundtrip.sh` reveals the dock before reading `itemGeometry`, and the interactions and unit suites now cover the broken icon, the missing and mode-000 folder, the group cycle and the unpin (the group-cycle step was corrected in v4.13.2).

- **Verification** — 300 Node + 149 Python unit tests, `qmllint` 0 errors, structure, security, i18n, manifest and plugin gates clean; live `indicators`, `ipc-roundtrip` and `teardown` pass. The group-cycle check this tag added was red under a per-monitor config (the probe copy inherited `perMonitorApps`), so the "live `interactions` pass" line first published here was wrong; v4.13.2 corrects the fixture and carries the green run. `Dock.qml` stays at its 2 378-line ceiling.

### v4.13.0 — 2026-11-01

The macOS look names its icons the way the Dock does, and the Windows taskbar's Start button opens the dock's own panel.

- **The Dock's hover callout** — a new look key, `labelChip` (`dock` by default, `macos` in the macOS preset): the hover name becomes the Dock's dark label (#2b2b2b at 82%, no border, 5px corners, fixed #f5f5f5 ink, 8×3px padding, 13px system sans at regular weight) instead of this dock's chip. It waits the dock's tooltip delay rather than the name's 150 ms dwell, then sits a fixed 6px above the *magnified* icon's drawn top, centred on it, so it clears the enlarged artwork and rides the wave. One rule (`DockLabel.artRise`) places it for app tiles, app groups and pinned folders alike: measured 6.2px above the drawn art and within 0.5px of centre on all three, at 7.9–8.3:1 contrast. Every other look keeps its own chip — WhiteSur still shows the dock's.
- **The Windows Start panel** — `appsButtonAction` gains `start`, and the Windows preset pins it: the Omarchy button opens a panel anchored over itself with the same 6px gap as the dock's other popups, listing every installed app alphabetically in two columns in the dock's popup material. It scrolls past 560px, closes on <kbd>Esc</kbd>, a second press, another surface taking focus or a click elsewhere, and holds the keyboard grab only while open. The Omarchy grid stays available where Omarchy ships its files, and the Omarchy menu elsewhere. Each shipped look now pins its own action in its setup (Windows `start`, the rest `menu`), so a value saved on another machine cannot choose another surface: a stale `grid` is measured reaching the dock first, then overridden by the preset and saved back as `start`.
- **Background off keeps its popups readable** — v4.12.1 cleared the folder and group popups' fill along with the dock's card, which left bare text over a busy wallpaper. They now draw the same 28% ink plate and 45% rim as the collapsed group and folder tiles, with the frame ink as their text (5.9:1 on Tokyo Night, 8.5:1 on Catppuccin Latte), and a pinned folder tile takes that contrast frame too. The Start panel takes the same material. 0.16 is the tile weight that vanished, which is why 0.28 is measured rather than chosen.
- **Showcase imagery** — the README hero and the four detail plates are composed from frames taken by the live probe on a headless output: the macOS callout, the Windows taskbar and its anchored Start panel, and the background-off group and folder plates. The marketplace preview is the same hero.
- **Verification** — 300 Node + 148 Python unit tests, `qmllint` 0 errors, structure, security, manifest and plugin gates clean; the live `macos-tooltip` (app, group and folder tiles over a headless output), `apps-menu` (anchored, 91 apps, 97% of its box drawn, all four close paths), `interactions` (folder and group popups with the dock's material), `settings-navigation` (all 88 targets), `presets`, `label-metrics` and `teardown` suites pass, with the owner's config, shell PID and monitor list unchanged.

### v4.12.1 — 2026-10-31

The dock's own switches now reach every surface it draws, and an icon-theme change lands on the dock, not just on the desktop.

- **Searchable icon-theme dropdown** — v4.12.0's chip list is now one `SearchableDropdown`: it opens from the theme in use, filters as you type, moves with the arrow keys, applies with <kbd>Enter</kbd> and closes with <kbd>Esc</kbd> without applying. The control filters its own options; the old `DockIconTheme.filter()` helper and its test were removed rather than kept as a second search implementation.
- **Motion clips and refreshed imagery** — four clips recorded from a second Quickshell instance running this repository's own `DockHost.qml` on a headless output: hover, preset switching, settings search, and the icon-theme dropdown narrowing to `yar` and applying Yaru. A fresh hero, close-up and refreshed settings stills replace the older captures.
- **No background means no popup panel** — with *Show background* off, an app group's popup and a folder's popup now drop their fill and rim exactly as the dock's card does, and their text and tiles take the contrast colour the dock uses over the wallpaper. A group popup used to keep the theme's menu panel, so turning the dock's card off left a floating rectangle behind it.
- **Pinned folders on a transparent dock** — a folder tile's frame takes the theme's contrast end instead of the bar colour, and the icon index prefers a theme's largest artwork for a name. WhiteSur ships a dark 16×16 `places/16/folder.svg` beside its blue scalable folder, and `find` order decided which one a pinned folder drew; `mimes/` is indexed beside `mimetypes/` too.
- **Icon-theme switches follow through** — one queued re-read after an apply makes the index walk the new theme's inheritance chain. Every theme installed here (27 ids: WhiteSur, WhiteSur-dark, Adwaita, AdwaitaLegacy, HighContrast, breeze, breeze-dark and 20 Yaru variants) resolves its folder, app and file-type artwork from itself or a theme it inherits, about four seconds after the click.
- **The macOS preset is the dock you already run** — 47px artwork (was 53), the size this desktop is set to. Its zoom is the real dock's shape: the bar widens under the pointer while its height stays put, and the enlarged icons rise above its top edge. macOS does not grow the bar taller under magnification — the bar makes room horizontally and the icons bulge upward.
- **Verification** — 298 Node + 148 Python unit tests, `qmllint` 0 errors, structure, security, manifest and plugin gates clean; the live `interactions` (headless output, dock background off), `settings-navigation`, `theme-rescan`, `presets`, `label-metrics` and `teardown` suites pass, with the owner's config, shell PID and monitor list unchanged.

### v4.12.0 — 2026-10-30

The settings panel got one row contract, and the desktop's icon theme moved into it.

- **One row, everywhere** — every indexed setting is now reachable from the search box (88 of them), a row whose prerequisite is unmet stays visible with an explanation and a **Go to prerequisite** button instead of vanishing, and the pages say what they do: **Look**, **Apps & windows**, **Organize dock**.
- **Icon theme** — the first row under *Look* is a searchable chip list: type to filter the themes in the standard roots (`~/.icons`, `~/.local/share/icons` and `/usr/share/icons`), then click a chip to apply it to the whole desktop (`gsettings`, both GTK settings files, `~/.icons/default` and the KDE/Qt files when they exist). **Install WhiteSur** sits below the list while the macOS Big Sur set is absent; it fetches the icons once into `~/.local/share/icons`, applies them, and WhiteSur then appears as a normal chip.
- **Theme-first icons** — the dock's icon index now walks the active theme's inheritance chain from its very first scan. Before, the scan that starts at load, before the desktop answers which theme it uses, could leave fallback artwork in the index for the rest of the session.
- **Verification** — 299 Node + 126 Python unit tests, `qmllint` 0 errors, structure, security, manifest and plugin gates clean; the live settings suite drives all 88 targets, the icon-theme search and the WhiteSur row through the real QML with synthetic Qt keys, and leaves the desktop's config, shell PID and monitor list unchanged.

### v4.11.0 — 2026-10-30

The Windows preset now carries the taskbar's three zones and its clock, not just its bar.

- **Taskbar alignment** — a new `"taskbar"` alignment option (Settings → Placement & Alignment, panel layout only) puts the Omarchy Start button at the far left, centres the application row on the screen, and sends the folder/drive row and the clock to the right edge. The shipped Windows look uses it automatically; the floating dock only offers it with the panel layout, and falls back to centred with a hint when the panel is off.
- **The taskbar clock** — a two-line time and date at the right of the bar, updated by Quickshell's minute clock (zero polling timers), reading the shell's locale formats and clickable to toggle Omarchy's own calendar. Its width is reserved in the fit planner, so a full row overflows into OmaDock's existing **»** tile instead of growing under the clock.
- **The Windows hover** — a new `Highlight` hover effect draws a rounded wash behind the button, with no icon growth; the Start button gets the same treatment. It is a normal look option, so you can pick it for any preset.
- **The running pill** — taskbar mode draws Windows 11's short 12px running pill, widening to 20px and taking the accent while the app holds the focus, instead of one mark per window. Combined with `showMinimizedTiles: false` it is one icon per app through launch, minimize and restore.
- **Verification** — 276 Node + 118 Python unit tests, `qmllint` 0 errors, structure and security gates clean, plugin validate and manifest-check clean; the live `presets`, `interactions`, `label-metrics` and `teardown` suites pass on a headless output with a clean dock log, and the owner's config and shell PID were unchanged. The Windows bar was captured at full width with the apps exactly centred and the clock/right group detached from them.
- **Honest limit** — this is the dock's own taskbar surface: the Start menu, app tiles, running pills, previews, jump lists and the clock/calendar are OmaDock's. Windows' network, volume and battery tray icons are not part of OmaDock.

### v4.10.1 — 2026-10-30

A live pass on the new Windows taskbar found two corrections.

- **A minimized app keeps one tile** — minimizing an app made OmaDock add a second, 63px minimized-window tile beside the apps, which a taskbar never shows. A shipped look's setup now also carries `showMinimizedTiles`, and Windows turns it off: one icon per app, a grey dot while it runs minimized, the accent pill while it holds the focus.
- **The numbers match the pixels** — measured on the running shell, the bar is about 50px tall with 42px buttons and 24px artwork at this desktop's UI scale; these notes had said 48px and 40px.
- **Verified with the real pointer** — full-width bottom panel, centered icons, no labels and no magnification, a hover tooltip, and click-to-launch, click-to-minimize and click-to-restore on the bar itself. The owner's config was restored byte-identically afterwards.

### v4.10.0 — 2026-10-30

The Windows look is now the Windows 11 taskbar, and a shipped look can carry the placement its shape needs.

- **The Windows preset became the real taskbar** — the old look was a floating square shelf with 42px icons, zoom hover, hover labels and a mark per window, so applying it left a dock that looked and behaved nothing like Windows. It now applies the full-width bottom **panel**, centered and **always visible**: a slim bar (~50px at this desktop's UI scale) with 42px buttons and ~24px artwork, no magnification, no labels, square geometry, an acrylic #202020 fill blurred through the compositor, and **one rounded mark per app** — the focused app's mark is the accent pill, as on Windows 11. Window previews come from OmaDock's existing tooltips; a click still launches or activates and a right-click still opens the jump-list menu.
- **A shipped look can carry its setup** — `layout`, `alignment` and `autohide` now ride with a shipped preset (`DockPresets.js`), and `applyPreset` applies them before it saves. This is deliberately shipped-only: a preset you saved is read back with its look alone, so applying one never moves the dock. Without it, "Windows" could only ever recolor a floating, auto-hiding dock.
- **App-mode marks know the focus** — `indicatorMode: "app"` drew the same gray dot whether the app was focused or not. `DockMarks.markKind()` now turns the focused app's mark into the accent bar, so the taskbar's active-app pill is real; per-window mode keeps its three states unchanged.
- **Honest limits** — OmaDock has no system tray or clock, and the Omarchy button sits with the centered group rather than pinned to the far left. The taskbar preset covers the dock's own surface: centered applications, running marks, launch/activate, jump lists, previews and the full-width edge-to-edge bar.
- **Verification** — 273 Node + 118 Python unit tests, `qmllint` 0 errors, plugin validate and manifest-check clean, and the live preset suite green: Windows applies its taskbar placement with a clean dock log. The owner's config and shell PID were unchanged, and no test process or spare display was left behind.

### v4.9.1 — 2026-10-30

Five corrections to what v4.9.0 shipped, plus one owner for the popup material.

- **Autohide no longer latches a stale "no overlap"** ([#75](https://github.com/thepathless/omadock/issues/75)) — a scrolling workspace layout moves its columns without a Hyprland window event, so the 60 ms snapshot could be taken mid-move and keep the dock visible until a shell restart. A no-overlap answer now arms one 1.2 s re-measure, whose run cannot arm another; the normal debounce is untouched, and idle still costs nothing.
- **Distinct apps from one vendor stay distinct** ([#76](https://github.com/thepathless/omadock/issues/76)) — app matching accepted any shared candidate token, so `ai.storyteller.wordcraft`, `ai.storyteller.gridcraft` and `ai.storyteller.pdfcraft` collapsed into one pin with three windows. Names under the same vendor with different final tokens no longer match; `com.mitchellh.ghostty` ↔ `ghostty-gui` still does, and the notification path keeps its coverage.
- **Popups wear the dock's material, from one owner** — the folder and app-group popups borrowed the theme menu's surface while the dock card uses the look's own fill, so a custom background opened onto a foreign plate with dark text. `DockStyleLogic.popupSurface()` now derives fill, ink and glyph once; both popups and the live interaction check read that answer instead of reimplementing it, and a square look gives its popups a 0 radius.
- **A captured window keeps its own shape** — `ScreencopyView` has no implicit size, so previews fell back to the card frame and a square window came out wide. The capture now fits its source inside the frame and keeps the window's aspect, letterboxed over the card, and near-square windows are no longer clamped to 1.2.
- **A square preset's 0 radius survives a reload** — `applyLook` clamped every stored `cornerRadius` to at least 2, so the Windows look never matched its own preset key for key and its row could not read active. A stored 0 is kept; the 2 px floor stays on the drawn rounded radius.
- **The row-slot settle dies with its slot** — a `Qt.callLater` could run after a rebuilding row destroyed its delegate, logging `Property '_start' … is not a function`; the one turn now belongs to a child Timer that is destroyed with the slot.
- **Verification**: 270 Node + 118 Python unit tests, `qmllint` 0 errors, structure-check PASSED, security-grep clean, plugin validate and manifest-check clean, smoke PASSED, and the `interactions`, `presets`, `autohide` and `teardown` live suites green.

### v4.9.0 — 2026-10-30

Authentic macOS & Windows 11 presets, aspect-ratio preserved window previews, auto-clearing notification badges on window close, and contributor performance & lifecycle fixes.

- **Authentic macOS preset with OmaDock multi-window indicators** — floating 27px squircle shelf with frosted white glass (#ffffff, blur on, 0.5px specular rim, soft ambient shadow), wave fisheye hover magnification, and OmaDock's signature 3-state multi-window indicators (flat accent bar for focused, hollow dot for minimized, distinct mark per window).
- **Windows 11 Taskbar preset** — centered dark shelf (#202020), flat square geometry, zoom hover, subtle underline indicator bars, and hover tooltips.
- **Aspect-ratio preserved window previews** — `PreviewTile` (dock minimized window cards) and `WindowCardStack` (hover previews) now respect native window aspect ratios via `constraintSize`, preventing weirdly stretched thumbnails or distorted letterboxes.
- **Notification badge auto-pruning on window close** — closing an app's window (e.g. Ghostty after an Antigravity CLI run) immediately clears unread notification badges from the dock without requiring the app to be refocused first.
- **Model performance cache** — contributed by [@Reflectionist](https://github.com/Reflectionist) ([#77](https://github.com/thepathless/omadock/pull/77)): `getCandidates` results are cached and `applyTerminalIdentities` deduplicates title-change rescans, eliminating redundant full dock rebuilds.
- **Reaped udevadm monitor on removal watch exit** — contributed by [@MikeNoppo](https://github.com/MikeNoppo) ([#79](https://github.com/thepathless/omadock/pull/79)): `scripts/drive-removal-watch.py` now registers `PR_SET_PDEATHSIG` so child `udevadm monitor` processes never orphan when OmaDock stops.
- **Preset streamlining** — niche showcase presets pruned to highlight OmaDock's signature trio: `thepathless:ristretto`, `macOS`, and `Windows`.
- **Verification**: 268 Node + 118 Python unit tests, `qmllint` 0 errors, structure-check PASSED, plugin validate and manifest-check clean, smoke PASSED.

### v4.8.0 — 2026-10-21

OmaDock meets Omarchy 4.5: floating workspaces get one dock, the Omarchy button opens the app grid, and the dock speaks your language.

- **Choose which dock floating workspaces get** — contributed by [@priard](https://github.com/priard) ([#72](https://github.com/thepathless/omadock/pull/72)): Omarchy 4.5 brings floating workspaces (Super+L) and its own dock on them. New **Settings → Position & visibility → Advanced visibility → Floating workspaces**: *Hide Omarchy dock* (default — OmaDock everywhere), *Hide OmaDock* (Omarchy's dock on floating workspaces instead), or *Show both*. The choice is offered only where Omarchy 4.5's dock exists; on 4.0 nothing changes.
- **Omarchy's app grid behind the Omarchy button** — contributed by [@priard](https://github.com/priard) ([#73](https://github.com/thepathless/omadock/pull/73)): a new **Settings → Organize dock → Omarchy button opens** choice between the Omarchy menu and Omarchy 4.5's searchable app grid. Apps can be dragged out of the grid onto the dock — the drop line shows where they land, and letting go pins or moves them. The grid is Omarchy's own, loaded only on first open; if it cannot load, the button opens the menu as before.
- **The dock speaks your language** — contributed by [@priard](https://github.com/priard) ([#74](https://github.com/thepathless/omadock/pull/74)): dock strings now follow Omarchy's display language (Setup → Language, 4.5+), with **Polish** shipping as the first translation. Settings rows, menus, tooltips and popups translate themselves; untranslated strings fall back to English. On Omarchy 4.0 the dock stays in English. Adding a language is documented in the new Translations section of the README.
- **Verification**: 268 Node + 116 Python tests, `qmllint` 0 errors, structure-check PASSED, plugin validate and manifest-check clean, smoke PASSED, live probe suites (presets, label-metrics, tasks, teardown) green.

### v4.7.0 — 2026-10-17

Drag-and-drop you can feel, dividers that disappear, and badges that know what your apps are doing.

- **A drag that lifts off the row** — contributed by [@priard](https://github.com/priard) ([#69](https://github.com/thepathless/omadock/pull/69)): the dragged tile now rises into a live copy that follows the pointer while the row parts where it will land — and the dock holds its width throughout, so the drop target no longer flickers under a still pointer and pinned apps stop popping out and back in on drop.
- **Steady drop places, groups on a held hover** — contributed by [@priard](https://github.com/priard) ([#70](https://github.com/thepathless/omadock/pull/70)): neighbours move once, past their middle, instead of jumping back and forth across three zones; resting half a second over an app or group shows its halo, and only then does a drop make or fill a group — a quick drag can no longer create one by accident. Group changes (forming, filling, dragging out, ungrouping) hand their slots over instead of growing and shrinking on opposite curves.
- **Hidden dividers** — contributed by [@priard](https://github.com/priard) ([#68](https://github.com/thepathless/omadock/pull/68)): a new Hidden divider style for docks whose plates already show the sections — no line, and the sections meet exactly one ordinary gap apart.
- **Smart media, privacy and progress badges** — contributed by [@NothingManTR](https://github.com/NothingManTR) ([#71](https://github.com/thepathless/omadock/pull/71), building on #67): a tile shows what's playing (with WebApp attribution, so YouTube in a dedicated tile badges the tile while the host browser yields), when the microphone is live, and how far a long download or build has come — with a stacked layout when several states are active at once.
- **Verification**: 254 Node + 116 Python tests, `qmllint` 0 errors, structure-check PASSED, plugin validate and manifest-check clean, smoke PASSED.

### v4.6.1 — 2026-10-15

Corrections to what v4.6.0 advertised, plus one internal restructure. Nothing in this release changes what the dock looks like on screen; the two behaviour fixes are both in the wrapper's answer and in what the published notes claimed.

- **`scripts/omadock-task.sh` no longer reports a success it did not have.** `qs -p <shell> ipc call omadock <fn>` prints `Function not found.` on **stdout** and still exits **0** for a function the running dock does not expose, so the old wrapper's direct IPC forms answered `ok` against a shell that had none of `reportTask` / `clearTask` / `taskStatus`. It now probes the target's function list first and fails loudly — non-zero, with the reason on stderr — and `OMADOCK_SHELL_PATH` points it at a dock that is not your own. A wrapped command still exits with the wrapped command's own status.
- **A callerless mode is gone.** The v4.6.0 notes offered `omadock-task.sh hook pre|stop` for agent events; nothing in the repository ever called it, and the published v4.6.0 release notes now carry a correction pointing here.
- **The status look has one owner.** The tile's badge and its hover chip read the same palette (`DockTasks.js`); `components/DockItem.qml` kept its own copy of the three colours and of the chip's label text, so the two could disagree about what a status looks like. A unit test now scans every `.qml`/`.js` outside `tests/` and fails if a status colour is spelled anywhere but `DockTasks.js`.
- **One source for task status, one owner for app identity** — a structural pass with no observable change. `Dock.qml` no longer mirrored the host's task map next to the copy `DockScreenLogic` pulled: `sharedState.taskStatus` is the only writable map, exposed as `readonly property var taskMap`. `DockTasks.js` no longer carried its own `.desktop` strip *and* its own nine-entry alias table; `DockModel.js`'s `cliAppId` is the only table, injected into the task module. The task path keeps a deliberately stricter rule than the notification path — a task for `ghostty` must not badge the separate `ghostty-gui` app — and both rules are documented and pinned by tests.
- **The notification path's routing is pinned spelling by spelling**, since widening `cliAppId` also feeds it. All 28 CLI/agent spellings resolve to exactly the tile they resolved to in v4.6.0, and no candidate set shrank (asserted directly, not by eye). **How much of the widening is observable was then measured rather than assumed**: the candidate builder also splits an id on dots and dashes, so for 26 of the 28 spellings the canonical name is already in the token set — deleting the `claude-code → claude` rule changes no route at all — while only the `agy` family depends on the table (`agy` splits to itself, so `antigravity` can only arrive through `cliAppId`), and deleting that single rule turns 4 of the 5 new tests red, naming `agy` and `org.omarchy.agy`.
- **Two honest limits**: the notification widening was proved by routing synthetic notifications for those spellings, because a real one cannot be produced from a test; and a status badge is never `visible` inside the hidden probe dock (Qt Quick cascades `Item.visible` from ancestors), so the live suite asserts the level and anchor that drive its drawing instead.
- **Verification**: 251 Node + 116 Python tests, `node --check` ×12 (CI's gate, plus the three remaining root modules), `qmllint` 0 errors (its warnings are the standing import/type-resolution and unqualified-access class — the count moves 2609 → 2610 because qmllint cannot resolve the new `sharedState.taskStatus` read that makes the host's map the single source, and every warning normalises to a class v4.6.0 already had), structure-check PASSED, security-grep, shaders-in-sync, manifest-check and `omarchy plugin validate` all 0, smoke PASSED, and the `tasks` / `presets` / `label-metrics` / `teardown` live suites green. **One suite is red and it is not this release**: `tests/live/interactions.sh` stops at its folder-menu step (`the folder menu never reached its name field ("no folder item")`) when the dock has no folder pinned, and the identical failure — same step, same message — reproduces on the published `v4.6.0` tree, so it is the local configuration, not the code. Every other surface it drives (the app menu, the group popup, the settings panel's ten pages, the dock log) passes.

### v4.6.0 — 2026-10-15

- **Developer Task HUD** — contributed by [@NothingManTR](https://github.com/NothingManTR) ([#67](https://github.com/thepathless/omadock/pull/67)): a dock tile now shows the progress of long-running terminal and CLI work. A blue `●` marks a command or AI coding agent that is still running, a green `✓` marks one that finished with exit code `0`, and a red `!` marks a failure — with a hover chip naming the command, how long it took and its exit code. The badge clears as soon as you focus the app, and work reported for a CLI tool that has no icon of its own falls back to its host terminal.
- **`scripts/omadock-task.sh`** wraps any command (`omadock-task.sh cargo build --release`) and reports directly over IPC (`reportTask`, `clearTask`, `taskStatus`) for shell prompts. Its exit status is the wrapped command's own, and every direct IPC form fails loudly — non-zero, with the reason on stderr — when no dock is reachable.
- **Zero background cost**: the HUD is pure event-driven IPC and reactive bindings — no polling timers, no background loops, still 0.00% idle CPU.
- **Fixes on integration**: a task filed for one app can no longer badge a *different* app whose identifier merely contains it (`foot` vs `footclient`), while a reverse-DNS desktop id such as `com.mitchellh.ghostty` still reaches its bare name; the status colour is always a fully resolved colour, so a badge can never draw with an unresolved one.
- **Verification**: 244 Node + 116 Python tests, `qmllint` 0 errors, plugin validate and manifest-check 0, smoke PASSED, and the live suites green — including a new `tests/live/tasks.sh` that drives the HUD end to end over IPC and reads the drawn badge back out of a running dock.

### v4.5.1 — 2026-10-14

- **Marketplace `"dock"` search & taxonomy alignment**: Updated the manifest display name to `"Dock (OmaDock)"` and standardized `tags` to the allowed marketplace taxonomy (`["launcher", "quickshell", "hyprland"]`), elevating OmaDock into the Tier 1 prefix bucket for `"dock"` queries while keeping `"OmaDock"` searchable.
- **Nested worktree scanner & resource cleanup**: Excluded the nested `experiment/` worktree in `test_motion_durations.py`, `test_qml_self_binding.py` and `test_qtquick_color_shadowing.py` during repo-root runs, closed the `/proc/status` handle in `test_bench.py`, and ensured `drive-removal-watch.py` closes `mounts_file` and reaps its `udevadm` child on exit.
- **Visual showcase & XERJ Corpus Hub recognition**: Restored the full desktop showcase banner (`preview.png` / `assets/preview-desktop.png`), refreshed the close-up and nameplate assets on an isolated headless output, removed `assets/laptop-fund.svg`, and added the **XERJ Corpus Hub Reference Implementation** badge recognizing commit `6e03889`.
- **Verification**: 239 Node + 116 Python tests, `node --check` ×11, `qmllint` 0 errors, structure-check PASSED, security-grep 0, `omarchy plugin validate` 0, manifest-check 0, smoke PASSED, and headless `interactions.sh` / `presets.sh` / `label-metrics.sh` / `teardown.sh` green.

### v4.5.0 — 2026-10-12

- **Contributor Pull Requests**: Integrated eight pull requests from [@priard](https://github.com/priard) (#58–#65) preserving contributor commit history:
  - Motion easing with Animations Full / Reduced / Off settings (#59).
  - Screen-fitting cascade with `»` overflow tile (#64).
  - Pill dock plate geometry and removable drive plates (#60).
  - Pinned app labels active only while running (#63).
  - Deferred label name shortening (#61).
  - Both-sides alignment minimum gap floor (#62).
  - Screencopy guard when dock output is disconnected (#58).
  - Yaru device artwork priority for external drives (#65).
- **Web App Matching**: Pinned web apps no longer misidentify desktop entries with absolute `Icon=` paths (#66, reported by [@murdialthaf](https://github.com/murdialthaf)).
- **Group Renaming**: Isolated text input instantiation to active editing mode, preventing idle Wayland clipboard subscriptions.
- **Verification**: 239 Node + 116 Python tests passing, zero QML lint errors, verified on live Quickshell instance (2 jiffies / 6s idle).

### v4.4.2 — 2026-10-11

- **The Rename field is built when you rename, not when the menu opens.** A
  `TextInput` that is only being *displayed* still takes Qt's clipboard
  subscription, and on Wayland that subscription reads a foreign clipboard
  offer with no paste gesture. Measured on a headless output with the dock's
  menu open and a 12-byte offer set by an outside client (never completing):
  the displayed row read the offer 15–17 ms after it appeared, the shell grew
  6–9 MB and one `state` IPC call took ~520 ms instead of ~24 ms. The same
  menu with its `TextInput`s destroyed read nothing and stalled on nothing.
  `ContextRenameRow` now creates its field on Rename and destroys it on
  finish, so a menu that is merely open subscribes to nothing.

### v4.4.1 — 2026-10-11

- **The dock survives Qt 6.12, which Omarchy's edge channel now ships** — Qt 6.12 added a `Color` singleton to QtQuick, and an unqualified `Color` in a file that imports QtQuick without a version resolves to *that* instead of the shell's `qs.Commons` singleton the dock is written against. The dock still instantiated and answered IPC, but every colour it asked for was `undefined` — 221 error lines in its own log (`Cannot read property 'background' of undefined`, `Unable to assign [undefined] to QColor`), colourless tiles, and the theme-change `Connections` silently unmatched — and it does not recover on its own. The import is now pinned to the version the plugin is built and verified against (`import QtQuick 6.11`) in the 43 files that use `Color`, a one-line change per file that keeps the shadowing type out of scope; nothing else moved. `tests/unit/test_qtquick_color_shadowing.py` is the guard: a file that uses a bare `Color` with an unpinned or too-new QtQuick import fails the suite, and a pinned and a colour-free file stay passing, so the rule cannot pass vacuously.
- **Verification** — on the installed Qt 6.12.0 with the edge shell: the dock's own surface (a second Quickshell instance running `DockHost.qml`, hidden, against a byte-copy of the owner's config) goes from **221 runtime-error lines to zero**, with `tests/live/presets.sh`, `tests/live/label-metrics.sh` and `tests/live/teardown.sh` green on it; 193 node + 113 python tests, `node --check` over the seven root modules, `qmllint` with zero errors, and the structure, security, shader and manifest gates plus `omarchy plugin validate` all green. A shell that was already running keeps the code it loaded, so the fix takes effect at the next shell restart.

### v4.4.0 — 2026-10-11

- **Plates now nest, and they work in a split dock** (thanks [@priard](https://github.com/priard), [#51](https://github.com/thepathless/omadock/pull/51)) — a new `Nested` choice under *Labels → Corners*: plates meet each other and the dividers square, and the plates at a panel's edge round along the dock's own radius less the plate gap, so the two curves run parallel — a pill dock ends in pill-ended plates, a square dock or the panel gets square ones. Which plate stands at its edge is **counted, not measured** (`DockLabels.plateEdges`, pure and unit-tested over eight cases), so the magnification wave cannot move an edge, and plates no longer switch themselves off under *Split sections*: every section keeps its own plate rules and rounds with its own panel. `Dock` stays the default and no config changes.
- **The side column draws full-size marks** (thanks [@priard](https://github.com/priard), [#52](https://github.com/thepathless/omadock/pull/52)) — window marks in a plate's upright column used the dense dot, so two or three dots beside a plate looked smaller than the same app's dots under an icon elsewhere. The column now keeps the full dot and draws the upright bar as thick as it, with `DockMarkGeometry` still the single owner: the cell the row draws in and the room the plate reserves both follow, so nothing else moves.
- **An opened group's icons move with the pointer, and its badges and marks take the dock's look** (thanks [@priard](https://github.com/priard), [#54](https://github.com/thepathless/omadock/pull/54)) — the icons in a group popup never received hover at all, so Lift, Glow and Glitch stood still there while every dock item moved; the cell now passes its hover on and the badge rides the icon's own overlay. Two bindings that resolved to the *child's* own `root` (`BadgeMark`, `DockIndicator`) meant badge digits fell back to white whatever the badge colour and the marks drew without the dock's scale — they now take `cellItem.root`, and a new rule in `tests/unit/test_qml_self_binding.py` fails any plain name bound into a plugin type when it is one of that type's own properties (it flagged exactly those two lines).
- **A right click inside a group opens that app's menu instead of silently ungrouping it** (thanks [@priard](https://github.com/priard), [#56](https://github.com/thepathless/omadock/pull/56)) — one slip used to take an app out of its group, and a grouped app had no way to reach its windows, desktop actions, media controls or *Close Window*. The menu opens over the cell with **Remove from Group** standing in for Pin/Unpin there; the cell reads everything it needs into locals first, because closing the group destroys the cell whose handler is running.
- **Both sides now ends where Right alignment puts it** (thanks [@priard](https://github.com/priard), [#53](https://github.com/thepathless/omadock/pull/53)) — `spreadGap` took two spacings off a value that already held one, so folders and drives stopped short of the card's inner edge (13 device px on the right against 6 on the left at 1.5x). The call site had been passing the gap item's `x` all along, so the parameter is renamed for what it is and the arithmetic follows; the resting shift of the right group loses the matching extra spacing, dividers measure from the row they sit in, and a stored *Both sides* with no split now marks the alignment the dock actually draws. The live suite's slack for this (`row_gap + 2`) is tightened to the 1 px floor.
- **Menus keep their bottom border at a fractional scale** (thanks [@priard](https://github.com/priard), [#55](https://github.com/thepathless/omadock/pull/55)) — the popup surface was a half device pixel short at 1.5x, and the compositor's rounding took the last row, which is exactly where the menu's bottom border is drawn: every menu of an odd logical height lost it. The surface now grows to the next whole device pixel.
- **Dragging an app group no longer logs a TypeError on every pointer move** (thanks [@priard](https://github.com/priard), [#57](https://github.com/thepathless/omadock/pull/57)) — `handleGroupDragMoved` still called `rowIndicatorX`, retired together with the accent drop line, so each move printed `TypeError: Property 'rowIndicatorX' of object DockCard is not a function`. The dead call is gone; nothing else referred to either name.
- **The six-window column check now recognises the shape it is named for** — `tests/live/indicators.sh` asked one mark to stand 1.6x its neighbours' height, which is the accent bar, but past five windows the count moves into the `+N` pill and no bar is drawn there, so the tallest ink is the pill's own text: a ratio a few levels off a dot whatever the marks are worth, and full-size column dots (above) pushed it under the line. The check now accepts the bar lying along the row or standing upright in a column, and past five windows the pill, which spans *wider* than the dots instead of taller. A laid-down bar and a column of equal squares still fail, the count and centre checks are untouched, and the suite stays at its 352-line cap.
- **Verification** — 193 node + 111 python tests, `node --check` over the five root modules, `qmllint` with zero errors, the structure and security gates, `shaders-in-sync`, `manifest-check`, `omarchy plugin validate` and the dock smoke test, all green; all seven live suites green on the restarted shell (`presets`, `label-metrics`, `layout`, `indicators`, `place-restore`, `config-fuzz`, `ipc-roundtrip`); shell log clean over 8 s and 2 / 3 / 2 CPU jiffies per 6 s idle (target ≤ 3). Seven PRs merged as real merges (never a squash) so the contributor commits survive, in numeric order, with `#53`'s predicted `DockCard.qml` conflict resolved by keeping both sides of it.

### v4.3.4 — 2026-10-09

- **The live harness was leaving litter on the machine it promises not to disturb** — a dock spawns helpers through `Process` (`scripts/drive-removal-watch.py`, the folder scanner) and a helper does not exit with the Quickshell process that spawned it: it is reparented to the user's systemd and keeps polling with no parent. Stopping only the shell therefore leaked **one helper per probe session**, and **80** had accumulated on this desktop before it was noticed. `probe_stop` now kills the probe's whole process group (the session is started with `setsid --fork`, so the group is the shell and everything it spawned) and hunts any descendant that left the group by PID; `probe_cleanup` fails, with the command lines named, if a process of the session or its scratch directory survived. Measured: three sessions leaked three helpers before (with `probe_cleanup` returning 0 throughout), zero after, with the live dock's own helper untouched.
- **That rule is a test now, not a habit** — `tests/live/teardown.sh` starts fresh sessions, stops them, and counts what is still running afterwards by two independent views: any process left in a session's process group, and any helper that outlived its session (excluding the live dock's own, which must still be there). Run against the previous harness it fails, naming both leaked processes; against this one it passes. Because `probe_cleanup` itself now fails on a survivor, every live suite fails on the next leak instead of accumulating more; `PROBE_BODY` was added to the harness so a test can put its own QML inside the probe's `ShellRoot`.
- **A queued name shortening could read metrics that were already destroyed** — `components/DockLabel.qml` shortens a tile's name with a search that writes into the label's own `TextMetrics` (`probe.text = t`), and the call is deferred, so it can land in the window where a delegate's children have been destroyed and the label itself has not. There the write is a null dereference. This is not hypothetical: the quickshell logs hold **seven** occurrences today, every one at `DockLabel.qml:97` — `TypeError: Value is null and could not be converted to an object (exception occurred during delayed function evaluation)` — and the live suite's clean-log check failed on one of them. `reshorten()` now returns unless its metrics exist (a no-op on the ordinary path), and `tests/live/label-metrics.sh` manufactures the state on demand with the real dock: it destroys a real label's two `TextMetrics` from outside, proves the deletion landed (the label's children go 9 → 7), and calls `reshorten()`. Without the guard the call throws the exact wild message; with it the call is a no-op and the label keeps the name it had. The same test first pins the ordinary path (a 38-character name really is shortened to `A Deliberately Long`), so a guard that broke shortening could not pass.
- **Verification** — 180 node + 102 python tests, `node --check` over every root module, `qmllint` with zero errors, the structure and security gates, `omarchy plugin validate`, the manifest check, the shader gate and the dock smoke test, all green; `tests/live/presets.sh` green on both harness paths; `tests/live/teardown.sh` green at three sessions (and red against the previous harness, naming the leaks); `tests/live/label-metrics.sh` red without the guard and green with it, twice. `omadock.json` (md5 `f16967d3…`) and the shell PID (805789) were unchanged throughout, nothing was shown on screen and no shell restart was needed.

### v4.3.3 — 2026-10-09

- **The 4.3.2 fix was only half a fix, and CI said so** — that release removed the gate's staging file from an `EXIT` trap, which covers a killed read on **bash** and not on **dash**. The new leak test failed on the CI runner, where `/bin/sh` is dash: one staging file survived every kill, each holding the content of a watched file, up to that file's ceiling. It reproduces on a real dash (3 of 3 kills leaked under dash, 0 of 3 under bash), and the gate spawns `sh`, so the trap only ever worked on a host whose `/bin/sh` is bash. The trap now names the signals — `TERM INT HUP` alongside `EXIT` — which every POSIX shell runs, and both flavours are clean after it (0 of 3 either way).
- **The test stopped assuming the host's shell** — the kill test runs against every POSIX shell the machine offers (`sh`, plus `dash` when it is installed; on CI both are dash), so a shell-dependent cleanup cannot pass again by being measured on the wrong shell. It also runs the kill against a `TMPDIR` with a space and against one that cannot be used, and it asserts the staging file is gone in each. Against the gate that shipped as v4.3.2 the test fails on the space (both shells); against this one it passes everywhere.
- **The gate's script is extracted, never re-typed** — the tests lift the shell script straight out of `CappedFileView.qml` so they exercise what the dock runs. The extractor took only single-quoted elements, which would have quietly dropped any line written the other way and left the rest passing; it now reads both quote styles and unescapes them, and the older `CappedFileView` case in `tests/unit/test_helpers.py` shares that one extractor instead of carrying its own.
- **The cleanup command is expanded, not pasted together** — the trap body had the staging file's path interpolated into it, so the shell re-read the finished string as a command line: a `TMPDIR` holding a space split the path into two names and `rm` removed neither, leaking one staging file per killed read for the hosts that name such a directory. The path is now quoted inside the payload and expanded when the trap runs, so it is never re-parsed — a space, either quote character, a missing or unwritable `TMPDIR` all clean up (the kill was repeated across all of those shapes: no staging file left behind in any, and the killed read still answers 2, so nothing is applied).
- **Note on process** — v4.3.2 was published while its CI run was red, which is the one thing a release gate exists to prevent. The failure was a real defect rather than a flaky test, so the release stands as a correction rather than a re-tag, and its GitHub release notes carry a line pointing here. The other 4.3.2 changes — the `TMPDIR` fallback, the harness process filter, the six-preset config — were verified again here and are unchanged.
- **Verification** — 180 node + 102 python tests (the python suite also run with a real `dash` on `PATH`, so both shells are covered locally), `node --check` over every root module, `qmllint` with zero errors, the structure and security gates, `omarchy plugin validate`, the manifest check and the dock smoke test, all green. The live suite passes on the maintainer's config, a fresh install and a maximum-six-presets config; two 30-round save/delete storms leave **0 staging files**, and the 20-round storm reports 0 anomalies and 0 parse failures with `omadock.json` (md5 `f16967d3…`) and the shell PID unchanged.

### v4.3.2 — 2026-10-09

- **Two defects in the read path v4.3.1 introduced, both found by an adversarial pass over that release** — (1) the staging file the new gate uses leaked whenever a read was killed part-way. `CappedFileView.reload()` stops an in-flight gate when a newer read supersedes it, so every superseded read could leave a file behind — measured 6 of 6 under a controlled kill, each one holding the content of a watched file (up to the file's ceiling, 1 MiB for the config). The gate now removes its staging file from a trap, so a killed read cleans up exactly like a finished one; a SIGKILL cannot be caught, but then nothing survives to read it. (2) A temporary directory that cannot be written turned every read into "nothing happened" — which switches the dock off its own config: no edit applies, and a restart would come up on defaults. An unusable `TMPDIR` is enough to do it. Staging now falls back to `/tmp`.
- **The boundaries are pinned now, not assumed** — `tests/unit/test_capped_gate.py` grew from 5 to 10 tests covering the cases the pass walked through: an empty file reads as empty rather than as a refusal, a file four megabytes over a 64 KiB ceiling is refused without being read whole, an unreadable file is refused, an unusable temporary directory still reads, and a read killed mid-way leaves nothing behind. Run against the gate that shipped as v4.3.1, three of them fail — the leak and both temporary-directory cases — which is what makes them regression tests rather than decoration.
- **Two defects in the test harness the same release added** — the probe harness reported the owner's own dock as one of its leftover processes when it had never started (a bare `pgrep` with an empty directory matched `quickshell -n -p /usr/share/omarchy/shell`), and the preset suite turned red on an ordinary config that already held the maximum six saved presets. The harness now identifies its processes only once it has a directory, and the suite makes room on its disposable copy (printed as `(six presets already saved - removed preset_0 from the copy)`) instead of weakening the save assertion.
- **Verification** — 180 node + 102 python tests, `node --check` over every root module, `qmllint` with zero errors, the structure and security gates, `omarchy plugin validate`, the manifest check and the dock smoke test, all green. The live suite passes on the maintainer's config, on a fresh install and on a config holding the maximum six saved presets; the 20-round save/delete storm reports **0 anomalies, 0 parse failures and 0 runtime errors**, and no staging file or probe directory is left behind. `omadock.json` (md5 `f16967d3…`) and the running shell's PID were unchanged in every run — no shell restart.

### v4.3.1 — 2026-10-09

- **A config read that caught the file mid-write handed the dock a truncated document** — the pre-read gate behind every watched file sized the path, then read exactly that many bytes. `omadock.json` is written atomically (a temporary file and one rename) and it grows as you work, so a rename landing between the two steps made the gate emit the first `len(old)` bytes of the **new** file — a prefix of a JSON document, which is not JSON. The dock's answer to a parse failure is defaults, so the list of presets it holds in memory emptied right after one was saved and the look fell back with it; the file on disk was always intact. It showed up as a live test that failed roughly one round in three with `Failed parsing omadock.json` in the dock's log. The gate now reads **at most one byte past the ceiling and counts what actually came out**: a file replaced mid-read is emitted whole instead of as a prefix of itself, and a file over the cap is still refused the same way it was (nothing enters the shell beyond the ceiling). Pinned by `tests/unit/test_capped_gate.py`, which slows the read, replaces the file with a longer one inside that window through a real rename, and demands the whole new document — it answers `{"autohide": true,` without the fix.
- **A read older than the dock's own write is no longer applied** — the write is asynchronous even though the file is replaced in one step, so a read that started before it could land after it holding the file as it was: a preset that had just been saved disappeared from the list, pins that had just been made came back. The read layer now remembers the content of its own last write and holds back any read that does not carry it, asking again a bounded number of times (four, well under half a second) so **an edit made outside the dock still wins** — the live suite fails if one stops landing, which is the case a hold-off like this can break. Both failures are the same shape: content that is true of a file the dock wrote, applied at the wrong moment.
- **The live preset surface now has its own suite, and it does not touch this desktop** — `tests/live/presets.sh` runs on the non-intrusive harness (`tests/live/probe.sh`, usable by any suite; the tests table describes it once, with the hooks it takes). It covers `presets()` shape (one row per name, no name both shipped and saved, every saved preset listed), `applyPreset` **by name** for every shipped look including `Nameplates` and `Silkscreen` with their label keys read back out of the config, the id-is-not-a-name trap, `deletePreset` `ok`/`not found` with the config rewrite, save-then-remove leaving every other preset and config key untouched, a hostile 10 000-character preset name stored bounded at 40 characters and stripped of control and bidi characters, an outside edit still reaching the dock, and a clean log. This is why the dock no longer executes stale code under test: the launcher runs Quickshell with QML watching off, so driving the running dock tests the **previous** release. `ipc-roundtrip.sh`, `layout.sh` and `config-fuzz.sh` remain for what a second instance cannot show and are now marked INTRUSIVE at the top of each.
- **Verification** — 180 node + 97 python tests, `node --check` over every root module, `qmllint` with zero errors, the structure and security gates, `omarchy plugin validate`, the manifest check and the dock smoke test, all green; the new live suite passes on the owner's config and on a fresh install (`PROBE_CFG_SRC`), and the 20-round save/delete storm that exposed the torn read now reports **0 anomalies and 0 parse failures** (it was 6 anomalies with parse failures before). `omadock.json` (md5 `f16967d3…`) and the running shell's PID were unchanged in every run, with no probe process or temporary directory left behind — no shell restart, and the desktop keeps running the code it loaded until its next restart.

### v4.3.0 — 2026-10-09

- **Two looks that show the names, because that is the look the pull-request record asked for** — the dock has carried name labels since [#47](https://github.com/thepathless/omadock/pull/47) (names beside the icons, a `Plate` that joins icon and name into one button, the window marks in an upright column, a bundled Silkscreen pixel font, ink that reads on any fill), and a preset has been able to hold all thirteen label keys the whole time — but not one of the five shipped looks turned them on, so the only way to see any of it was to build it by hand in Settings. Two shipped looks now do: **`Nameplates`** (names always on, joined by a plate, marks in the upright column) and **`Silkscreen`** (the same names in the pixel font, small on a pill, outlined), both read-only like every shipped look and both credited to [@priard](https://github.com/priard). Applying one is a click in *Settings → Presets* or the dock's right-click menu, and the label keys are applied through `DockLabels.pickLabelLook`, exactly as a saved preset's are.
- **What the record did *not* support, so it is not shipped** — panel layout ([#49](https://github.com/thepathless/omadock/pull/49)) is not a look key (`LOOK_KEYS` has no `layout`), so a preset holding it would silently do nothing; it stays a placement setting reachable from any look. [#13](https://github.com/thepathless/omadock/pull/13)'s "Zen / Arc-style gradient" has no matching gradient — `Dock.qml`'s palette is fixed (aurora, sunset, ocean, forest, rose, lavender, ember, citrus, mono and the theme) — and Wave magnification and launch bounce ([#2](https://github.com/thepathless/omadock/pull/2)) are motion, not a look. Inventing a look to fill the gap would be worse than five.
- **A shipped look's label values are now pinned by a test** — `pickLabelLook` keeps a label value only when it is one the labels accept and otherwise falls back to what the dock already holds, so a misspelled enum in a shipped look would ship a look that does nothing. `tests/unit/shippedpresets.test.mjs` now checks every label key of every shipped look against the label lists, and asserts at least one look shows names.
- **Deleting a preset, proved on the real surface** — remove one over IPC against a copy of a live config and the list shrinks by exactly that row (7 → 5 for two removals), the other presets and all 93 config keys survive, no shipped look is written into `omadock.json`, a shipped look and a repeat removal both answer `not found`, and removing the preset the look on screen matches hands the active mark to the shipped look of that name. `omadock.json` (md5 `f16967d3…`) and the running shell's PID were unchanged throughout — no shell restart.
- **Verification** — 180 node + 95 python tests, `node --check` over every root module, `qmllint` with zero errors, the structure and security gates, `omarchy plugin validate`, the manifest check and the dock smoke test, all green.

### v4.2.3 — 2026-10-09

- **The dock's biggest file got 203 lines smaller, without changing a thing it does** — `DockModel.js` is a composition root, and a composition root here may only shrink over time. Three groups of functions that nothing else in the file called have moved to the modules that own their concern, each move leaving the code itself untouched: the icon helpers (a folder path's icon name, a removable drive's icon, the icon-index parse, and the place/mimetype resolution a file in a folder stack shows) now live in **`DockIcons.js`**, and the three label text formatters (the workspace tooltip label, a folder stack's count and its "more" line) live in **`DockLabels.js`**. `DockModel.js` went 1529 → 1326 lines and its ceiling was lowered with every move, so it can never quietly grow back. Every caller now imports the module that owns the function, and the values each moved function produces are pinned by tests written against the old code before the move — the Yaru place paths and the monochrome Adwaita fallback that keeps vantablack and white themes black-and-white, the mimetype fallbacks, the "5+" capped count, "+ 7+ more", and a workspace with no number printing nothing.
- **The two `thepathless:ristretto` rows on this desktop were a stale screen, not a bug in the list** — the duplicate was fixed in v4.2.1, but this machine runs Quickshell with QML file watching disabled, so a running dock keeps the code it loaded and only shows a fix after the next shell restart. Checked against the owner's own `omadock.json`: today's code lists **7 rows with one `thepathless:ristretto`** — the saved preset, marked active, with the shipped copy of that name stepping aside — and no duplicate names at all.
- **Verification** — 179 node + 95 python tests, `qmllint` with zero errors, `node --check` over every root module, the structure and security gates, `omarchy plugin validate`, the manifest check and the dock smoke test, all green. The runtime proof ran a second Quickshell instance over this tree against a copy of the owner's config, with the owner's desktop untouched: the dock mapped, answered `state` and `presets()`, and logged no exceptions, while `omadock.json` (md5 `f16967d3…`) and the running shell's PID were unchanged.

### v4.2.2 — 2026-10-09

- **The preset row you saved keeps the active mark** — a saved preset and a shipped look can be key-for-key equal without sharing a name (the copy of a shipped look you save under a name of your own), and the shipped looks lead the list. The plain first match the dock used lit up the read-only shipped row and left your own editable copy reading as inactive. The choice now lives in `DockPresets.activeId()`: the row the user saved wins the tie and a shipped look answers only when no preset of yours matches. `Dock.qml` delegates to it, which also moves five lines out of the composition root (ratchet 2418 → 2412).
- **The live preset guard asserts the rule, not more** — it failed on *any* repeated name, so a hand-edited or restored `omadock.json` holding `Mine` and `mine` turned the round-trip test red over data this release never changed. It now fails only when one name is a shipped look and a saved preset at once — the bug it was written for — and still fails when a saved preset is missing from the list, so it stays closed on both halves of that bug.
- **Docs** — the `savePreset` example no longer asks for a name a shipped look already holds (a taken name falls back to `Preset 1`, `Preset 2`, …), and the `presets()` payload in the example shows the `builtin` field it documents.

### v4.2.1 — 2026-10-09

- **One row per preset name** — a preset saved before a look of the same name shipped (so the saved one did not exist yet, and saving refuses a name that is taken) was listed beside it, which read as the dock showing a duplicate. The preset list now carries a name once, and the collision rule lives where the list is built: `DockPresets.merge()` drops a shipped look whose name a saved preset holds. The saved preset is the one that keeps the name, because it is the row you can rename, update or delete — hiding it instead would spend one of your six slots on a row you cannot see, and rewriting or deleting it to settle a name would throw away a preset you made. Nothing in `omadock.json` is touched: the saved entry stays exactly as it is, and a fresh install, which has no saved presets, still offers every shipped look.

### v4.2.0 — 2026-10-09

- **Five looks ship with the dock** — `thepathless:ristretto` (the maintainer's own look), **Glass**, **Pixel**, **Mono** and **Panels** are always in the preset list, ahead of the presets you save, so a fresh install with no `omadock.json` still offers every one of them. They are read-only (no Update or Delete, and the name cannot be edited) and `presets()` marks them `builtin: true`. `DockPresets.js` holds the definitions — each one the keys that differ from `DockModel.DEFAULT_LOOK`, every other key filled from the defaults when the list is built — and the looks are made of vocabulary this repository's pull requests contributed: transparency and the panel switches (#12), the gradient fill, film grain, the pixel/dots/mono icon styles and the tone controls (#13), split sections (#14), theme-coloured dividers (#17), the Lift, Glow and Glitch hover effects (#19) and the rim that stays visible over a gradient (#45). `DockConfigLogic` merges them in front of the saved presets on load and writes only the saved ones back, so a shipped look never lands in a user's config.
- **The preset list is scriptable end to end** — `presets()`, `savePreset("<name>")` and `deletePreset("<id>")` join `applyPreset()` on the IPC surface: save the look the dock has right now under a name, list what is there, remove one by id (the round-trip lives in `tests/live/presets.sh`, which runs it in a second Quickshell instance and never touches this desktop). Shipped looks do not count against the six saved presets and are never removable.
- **Selecting a preset no longer parks the dock over the active window's bottom edge** — the card lifts by the room its drop shadow needs, and the panel's reserved band did not include that lift, so on any shadow-enabled look the card's top edge sat a few pixels inside window space and covered the bottom of whatever was underneath. The band now includes the shadow room (`Dock.qml`), the window keeps its full height, and the dock's own look is unchanged — measured live, a preset that turns the shadow on grows the reserved band 58 → 64 px with the card's top edge landing exactly on the band boundary.
- **Verification** — 170 node + 95 python tests, `qmllint` with zero errors, the structure and security gates, `omarchy plugin validate` and the manifest check, the live IPC round-trip (save → list → apply → remove, shipped looks included) and the dock smoke test, all green on this release; the shipped `thepathless:ristretto` matches the maintainer's live look on all fifty look keys.

### v4.1.1 — 2026-10-09

- **Selecting a preset no longer parks the dock over the active window's bottom edge** — the card lifts by the room its drop shadow needs, and the panel's reserved band did not include that lift, so on any shadow-enabled look the card's top edge sat a few pixels inside window space and covered the bottom of whatever was underneath (most visibly after choosing a preset). The reserved band now includes the shadow room (`Dock.qml`), so the window keeps its full height and the dock's own look is unchanged. Measured live: on a preset apply the reserved band grew 62 → 68 px while the window's bottom border stayed fully visible (0 → 720 border pixels inside the dock's columns).

### v4.1.0 — 2026-10-09

- **Name labels** (thanks [@priard](https://github.com/priard), #47) — every app, app group, folder and drive can carry its name beside the icon: `Always` keeps them out, `On hover` slides one out over its neighbours on an opaque pill after a short rest on the icon. Always-on names take a `Pill` behind the text or a `Plate` that joins icon and name into one button, with the window marks in an upright `Before icon` / `After name` column, a bundled Silkscreen pixel font, ink that reads on any fill, and **Rename…** in the right-click menu (blank restores the default).
- **Panel layout and Both sides alignment** (thanks [@priard](https://github.com/priard), #49) — `"layout": "panel"` spans the bottom edge as one full-width bar whose icons follow `center`, `left`, `right` or `spread`; Both sides sends the pinned folders and drives to the right edge. Split sections, drag gaps and dividers follow the placement, and the read-only `state` IPC reports the layout for scripts and tests.
- **Presets keep their shape over time** (thanks [@priard](https://github.com/priard), #48) — a preset saved before a look key existed now carries that key's default, so applying an old preset no longer leaves the key at whatever the dock happens to hold.
- **A parked window comes back to its workspace and its place** (thanks [@lordwotton29](https://github.com/lordwotton29), #50) — parking records the workspace's rectangles before the move and puts each window back on restore (exchanging windows when Hyprland rebuilt the tree differently), the restore target follows the **Restore on** setting (`Current workspace` or `Original workspace`), and the folder section can hold **command buttons** beside the pinned folders (`pinnedButtons`, bounded and shape-checked like the rest of the config).
- **Dock internals** — `Dock.qml` handed its behaviour to `components/logic/` modules; app groups scroll-cycle their member preview on the wheel and focus a member on click; the manifest description leads with "Dock for Omarchy" so marketplace search finds it.
- **Running marks sit dead-centre under their icon** — the marks row declared eight grid slots for at most five marks, and a grid reserves a gap for every slot it declares, so a lone dot or accent bar sat half a gap (2 px) left of the icon it belongs to; the row now settles its mark count in one place (`DockMarks.js`), which its dots, its grid and the overflow pill all read, how big a mark is and how much room a label plate reserves have the same single owner (`DockMarkGeometry.js`), which the row, the indicators and the plate all read, and a live test measures the marks' ink against their icons in the four shapes they take (a lone accent bar, the bar beside a dot, the upright column on a plate, and the pill past five windows). A mark is never bigger than the cell reserved for it either: the cell **is** the widest mark a row draws, so the hairline floor that keeps a mark visible has a single owner and a compact theme shrinks a mark and its cell together (`tests/unit/markgeometry.test.mjs` pins the pair across the compact scale too).
- **Verification** — the live suite now runs against the desktop it is on: the layout test derives its panel/edge thresholds from the shell's own outer gap and row spacing (reported by `state`), and the place test pins the two settings it asserts. Verified on this desktop: 164 node + 95 python tests, `qmllint`, `omarchy plugin validate`, config fuzz, IPC round-trip, layout, place-restore and indicator live tests, dock smoke test, and 2–3 jiffies / 6 s idle across three steady-state windows.

### v4.0.3 — 2026-10-04

- **Settings pages see the dock again** (thanks [@priard](https://github.com/priard), #40) — the settings pages were wired with `root: root`, which in QML binds to the page's own `root` property and stays null; they now receive the dock through the panel (`panel.root`), and a tree-wide test guards against this self-binding class of bug returning.
- **Group tiles keep their 2×2 grid** (thanks [@priard](https://github.com/priard), #41) — with one or two members the mini-icons grid keeps its full 2×2 shape (members sit in the top row where a third would join) instead of collapsing into a single centred row.

### v4.0.2 — 2026-10-04

- **Badges survive shell restarts** — notification counts and their dedupe keys round-trip through `~/.local/state/omarchy/omadock-badges.json` (bounded on both write and read), keeping the documented promise that counts stay until the app is focused even across an Omarchy shell restart; clearing on focus persists too.
- **Drive warnings can no longer be silently lost** — the unsafe-removal and missing-app warnings run through a `scripts/notify.sh` shim that calls `notify-send` with dash-safe arguments and falls back to Omarchy's own sender when `notify-send` is broken on the host (a libnotify ABI mismatch fails it at startup). Safe eject goes through the same shim.
- **Focus handoff fixes for parking and minimizing** — parking a window never leaves keyboard focus inside the parking-lot workspace, restore hands focus deterministically (a sibling window first, then the most recently used standing window), and window lookups accept both handles and hex address strings so restores work whatever format Hyprland reports.

### v4.0.1 — 2026-10-04

- **Classic indicator look restored** — running marks draw at their original dimensions again (5px dots, 4px micro-dots past five windows, 12×4 bars, 1.5px minimized rings). A contributor's fractional-scale fix had quietly thinned every mark by a pixel; that look change is reverted while the pixel-grid snapping it introduced stays.
- **App groups behave like pinned apps** — a group tile's indicator is the same row apps carry (one mark per member window, hollow dots for minimized, `+N` overflow), its accent bar follows the focused member's window, and the group's tooltip shows the member windows as live preview cards with the focused one in front.
- **Notification badge customization** — `badgeStyle` (count pill or dot), `badgePosition` (any corner) and `badgeColor` (accent, urgent, neutral), with settings rows and fuzzy-search entries. The badge now rides the icon through hover effects.
- **Contributor integrations** (thanks [@priard](https://github.com/priard)) — urgency on notifications without the shell service (#27), the badge following hover effects (#28), CI security grep and shader-source sync (#29), honest folder-stack truncation and failure labels (#30), warnings for drives pulled while mounted (#31), DockModel behaviour and gate tests (#32), live tooling and a dock benchmark (#33), and a preset-menu flicker fix (#36).
- **Contribution policy** — pull requests now target `experimental`, enforced in CI; `main` only receives verified release batches.
