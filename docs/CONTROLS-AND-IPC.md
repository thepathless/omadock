# Controls, Keybindings, and IPC

## Mouse & Drag Gestures

| Gesture | Target | Action |
| :--- | :--- | :--- |
| **Left Click** | Omarchy Button | Open launcher (`menu`, `grid`, or anchored `start` panel) |
| **Right Click** | Omarchy Button / Dock Surface | Open quick settings menu & presets |
| **Middle Click** | Omarchy Button | Launch default terminal emulator |
| **Left Click** | App Icon | Launch app, focus/cycle running windows, or restore parked window |
| **Middle Click** | App Icon | Launch a new instance |
| **Scroll Wheel** | App Icon / App Group | Cycle previewed windows; left-click focuses the selected card |
| **Right Click** | App Icon | Jump list (active windows, desktop actions, media controls, pin/rename/close) |
| **Left / Right Click** | Folder Stack | Toggle file stack popover (`stack` or `grid`) / open folder options |
| **Left / Right Click** | App Group | Open member collection popup / rename, column count, ungroup |
| **Left / Right Click** | Minimized Tile / Drive | Restore window or open drive / context actions & safe eject |
| **Drag & Drop** | Icons / Folders / Files | Reorder pins, drag running/grid apps to pin, dwell to form/fill groups, or drop files onto apps/folders |

## Hyprland Keybindings

Install defaults into `~/.config/hypr/bindings.lua` with:

```bash
~/.config/omarchy/plugins/omadock/scripts/bind-keys.sh
```

Manual bindings for `~/.config/hypr/bindings.lua` (Omarchy Lua syntax):

```lua
-- Toggle dock visibility
o.bind("SUPER + D", "Toggle omadock", "exec qs -p /usr/share/omarchy/shell ipc call omadock toggleVisibility")

-- Minimize focused window to dock (special:minimized)
o.bind("SUPER + M", "Minimize focused window", "exec qs -p /usr/share/omarchy/shell ipc call omadock minimizeActive")

-- Restore oldest parked window (FIFO)
hl.unbind("SUPER + SHIFT + M")
o.bind("SUPER + SHIFT + M", "Restore oldest minimized", "exec qs -p /usr/share/omarchy/shell ipc call omadock restoreLast")

-- Route Omarchy Apps shortcut to OmaDock's grid launcher
o.rebind("SUPER + ALT + SPACE", "Apps", "omarchy-shell omadock apps")
```

## Quickshell IPC Reference

Call methods against the active shell instance with `-p /usr/share/omarchy/shell`:

```bash
qs -p /usr/share/omarchy/shell ipc call omadock <method> [args...]
```

- `reveal` / `hide` / `toggleVisibility`: Show or hide the dock.
- `apps`: Toggle Omarchy's native app grid (falls back to `omarchy-menu`).
- `minimizeActive` / `restoreLast` / `restoreAddress("<addr>")`: Park or restore windows (`special:minimized`).
- `setAlignment("center" | "left" | "right" | "spread" | "taskbar")`
- `setLayout("dock" | "panel")`
- `setPosition("bottom" | "top" | "left" | "right")`
- `openSettings` / `openSettingsPage("presets" | "appearance" | "placement" | "behavior" | "folders" | "about")` / `closeSettings`
- `presets()` / `applyPreset("<name>")` / `savePreset("<name>")` / `deletePreset("<id>")`
- `reportTask(appId, status, exitCode, title, duration)` / `clearTask(appId)` / `taskStatus()` (also wrapped via `scripts/omadock-task.sh`)
- `status()` / `state()` / `itemGeometry()`: Inspect running dock state and rendered tile bounds.
