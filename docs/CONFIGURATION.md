# Configuration Reference

`omadock` stores settings in `~/.config/omarchy/omadock.json`, pinned applications in `~/.config/omarchy/dock.json`, and sticky notification state in `~/.local/state/omarchy/omadock-badges.json`. File changes reload live through the bounded `CappedFileView` reader.

## Annotated `omadock.json` Defaults

```json
{
  "alignment": "center",
  "layout": "dock",
  "autohide": true,
  "intelligentAutohide": true,
  "showRemovableDrives": true,
  "warnUnsafeRemoval": true,
  "minimizeMode": "active",
  "showMinimizedTiles": true,
  "minimizedInPreviews": false,
  "opacity": 1.0,
  "shape": "rounded",
  "cornerRadius": -1,
  "bgColor": "theme",
  "showBackground": true,
  "bgFill": "solid",
  "gradientPreset": "theme",
  "gradientStrength": 0.6,
  "grain": 0,
  "showShadow": true,
  "shadowStrength": 0.4,
  "showBorder": true,
  "borderWidth": 1.5,
  "borderOpacity": "theme",
  "glassStyle": "off",
  "surfaceGlass": 0,
  "glassRefraction": 0.65,
  "glassTint": 0.35,
  "glassDynamic": true,
  "blur": "system",
  "iconStyle": "original",
  "iconTint": "text",
  "iconGrid": 16,
  "iconSize": 0,
  "hoverEffect": "zoom",
  "animations": "full",
  "keepPointer": true,
  "showAppsButton": true,
  "appsButtonAction": "menu",
  "appsMenuCommand": ["omarchy-menu", "toggle", "root"],
  "showTooltips": true,
  "advancedTooltips": true,
  "launchBounce": true,
  "launchBounceFrom": "dock",
  "urgentBounce": "brief",
  "notificationBounce": "brief",
  "attentionHop": "same",
  "attentionSeconds": 10,
  "hiddenBounce": "wait",
  "showNotificationBadges": true,
  "badgeStyle": "count",
  "badgePosition": "top-right",
  "badgeColor": "accent",
  "pinnedFolders": [{ "path": "~/Downloads", "name": "Downloads", "icon": "folder-download" }],
  "appGroups": []
}
```

## Settings Reference

### Placement & Visibility

| Key | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `layout` | `string` | `"dock"` | `"dock"` (floating above the screen edge) or `"panel"` (full-width edge bar). |
| `alignment` | `string` | `"center"` | `"center"`, `"left"`, `"right"`, `"spread"` (panel or `splitSections`), or `"taskbar"` (`layout: "panel"` only). |
| `screen` | `string` | first monitor | Target output name (e.g. `"eDP-1"`). With `multiMonitor`, designates the audio/primary dock. |
| `multiMonitor` | `bool` | `false` | Instantiate one dock per connected monitor. |
| `perMonitorApps` | `bool` | `true` | Filter displayed windows to each dock's own monitor. |
| `autohide` | `bool` | `true` | Automatically hide the dock when pointer leaves or windows overlap. |
| `intelligentAutohide` | `bool` | `true` | Hide only when mapped windows on the dock's workspace intersect its bounding box. |
| `floatingDock` | `string` | `"hide-omarchy"` | On Omarchy 4.5+ floating workspaces: `"hide-omarchy"`, `"hide-omadock"`, or `"both"`. |
| `revealDelay` | `int` | `160` | Edge hover dwell before unhiding (`0–2000` ms). |
| `hideDelay` | `int` | `550` | Delay after pointer exit before hiding (`0–2000` ms). |
| `revealArea` | `string` | `"dock"` | `"dock"` (dock footprint) or `"edge"` (full edge excluding 48 px hot corners). |

### Look, Surface & Liquid Glass

| Key | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `showBackground` | `bool` | `true` | Draw dock surface behind tiles (`false` leaves icons floating). |
| `bgFill` | `string` | `"solid"` | `"solid"` (`bgColor`) or `"gradient"`. |
| `bgColor` | `string` | `"theme"` | `"theme"`, `"none"`, or a hex color string. |
| `gradientPreset` | `string` | `"theme"` | `"theme"`, `aurora`, `sunset`, `ocean`, `forest`, `rose`, `lavender`, `ember`, `citrus`, `mono`. |
| `gradientStrength` | `number` | `0.6` | Gradient blend strength over base background (`0–1`). |
| `opacity` | `number \| str` | `1.0` | Background alpha (`"theme"` or `0.0–1.0`). |
| `shape` | `string` | `"rounded"` | `"rounded"`, `"round"`, `"square"`, or `"theme"`. |
| `cornerRadius` | `number` | `-1` | `-1` for automatic radius from shape/height, or `>= 0` fixed logical px. |
| `showBorder` / `borderWidth` / `borderOpacity` | mixed | `true` / `1.5` / `"theme"` | Toggle card rim, stroke width (`1–6`), and rim opacity (`"theme"` or `0–1`). |
| `showShadow` / `shadowStrength` | `bool` / `number` | `true` / `0.4` | Drop shadow toggle and opacity (`0–1`). |
| `grain` | `number` | `0` | Film grain intensity (`0–1`). |
| `glassStyle` | `string` | `"off"` | `"off"`, `"classic"`, or `"liquid"` (optical directional rim + inner wall refraction shader). |
| `surfaceGlass` | `number` | `0` | Specular sheen and glass highlight intensity (`0–1`). |
| `glassRefraction` | `number` | `0.65` | Liquid Glass bevel depth and chromatic corner prism glint (`0–1`). |
| `glassTint` | `number` | `0.35` | Frosted backdrop fill density behind Liquid Glass surfaces and popups (`0–1`). |
| `glassDynamic` | `bool` | `true` | Pointer-reactive specular rim highlight when Liquid Glass is active (disable for static optical lighting). |
| `blur` / `blurSize` | `string` / `int` | `"system"` / unset | Hyprland blur override (`"system"`, `"on"`, `"off"`) and blur radius (`1–20`; restores previous `systemBlurSize` when leaving `"on"`). |
| `splitSections` / `sectionSpacing` | `bool` / `number` | `false` / `18` | Split pinned apps, running apps, and folders into separate panels (`0–48` px gap). |
| `dividerGeometry` / `dividerHeight` / `dividerStyle` / `dividerWidth` / `dividerOpacity` | mixed | `"classic"` / `70` / `"simple"` / `1.5` / `0.4` | Section divider proportions (`"classic"` vs `"long"`), theme/custom stroke, and opacity. |

### Icons, Labels & Indicators

| Key | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `iconSize` / `itemSpacing` | `int` | `0` / `4` | Fixed icon pixel size (`0` = automatic) and tile spacing. |
| `iconStyle` / `iconTint` / `iconGrid` | mixed | `"original"` / `"text"` / `16` | `"original"`, `"mono"`, `"pixel"`, `"dots"`; tint (`"text"`, `"accent"`, `"bw"`); cell grid (`8–32`). |
| `iconContrast` / `iconStrength` | `number` | `0` / `1` | Monochrome/dot contrast stretch and effect mix (`0–1`). |
| `iconHoverOriginal` / `iconHoverReveal` | `bool` | `false` / `false` | Restore original icon artwork on hover (optionally with dithered shader dissolve). |
| `hoverEffect` | `string` | `"zoom"` | `"zoom"`, `"wave"`, `"lift"`, `"glow"`, `"glitch"`, or `"off"`. |
| `animations` | `string` | `"full"` | Motion level: `"full"`, `"reduced"`, or `"off"`. |
| `indicatorMode` / `indicatorSize` / `indicatorInset` / `indicatorShape` | mixed | `"windows"` / `5` / `-1` / `"theme"` | `"windows"` (bar/dot/hollow per window, `+N` past 5) or `"app"`; mark size, inset, and shape (`"theme"`, `"rounded"`, `"square"`). |
| `folderColor` | `string` | `"theme"` | `"theme"`, `"symbolic"`, `"white"`, `"black"`, or an icon theme variant (`"Yaru-blue"`, etc.). |
| `labelMode` / `labelKind` | `string` | `"off"` / `"all"` | Side/hover item labels: `"off"`, `"always"`, `"hover"`; target `"all"`, `"apps"`, `"groups"`, `"folders"`. |
| `labelFont` / `labelSize` / `labelWeight` / `labelColor` | `string` | `"theme"` / `"medium"` / `"medium"` / `"auto"` | Font (`"theme"`, `"sans"`, bundled `"pixel"` Silkscreen), size, weight, and ink rule. |
| `labelBackground` / `labelShape` / `labelChip` | `string` | `"none"` / `"dock"` / `"dock"` | `"none"`, `"pill"`, `"plate"`; shape (`"dock"`, `"pill"`, `"rounded"`, `"square"`); hover callout (`"dock"` or `"macos"`). |
| `labelIndicators` / `labelPlateHeight` / `labelPinned` | `string` | `"before"` / `"icon"` / `"always"` | Plate mark layout (`"before"`, `"after"`, `"under"`), plate height, and idle pinned label visibility. |
| `labelReveal` / `labelEffect` / `labelMaxWidth` / `labelNames` | mixed | `"slide"` / `"none"` / `140` / `{}` | Reveal transition (`"slide"`, `"typewriter"`, `"scramble"`), text halo, max width (`80–240` px), per-app overrides. |

### Apps, Groups, Folders & Badges

| Key | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `minimizeMode` / `showMinimizedTiles` | `string` / `bool` | `"active"` / `true` | Click behavior on focused app (`"active"`, `"all"`, `"off"`) and docked preview tiles for parked windows (`special:minimized`). |
| `minimizedInPreviews` | `bool` | `false` | An app's (or group's) hover tooltip also lists its parked windows, after the ones on screen; scrolling to one and clicking the icon restores it. Useful with `showMinimizedTiles: false`, where parked windows have no other preview. |
| `restoreWorkspace` / `restoreSlot` / `keepPointer` | mixed | `"current"` / `false` / `true` | Target workspace on restore, swap-based tiling slot recovery, and cursor-warp suppression. |
| `showAppsButton` / `appsButtonAction` | `bool` / `string` | `true` / `"menu"` | Omarchy launcher tile visibility and surface: `"menu"`, `"grid"` (Omarchy 4.5+), or `"start"`. |
| `appsMenuCommand` | `string[]` | `["omarchy-menu", "toggle", "root"]` | Command run when the apps button or a missing app grid falls back to the desktop menu. An argv array (no shell), e.g. `["omarchy-shell", "shell", "toggle", "io.github.maajix.spotlight", "{}"]` or `["rofi", "-show", "drun"]`; invalid values fall back to Omarchy's menu. |
| `showTooltips` / `advancedTooltips` / `tooltipDelay` / `wheelStepDelay` | mixed | `true` / `true` / `450` / `150` | Hover tooltip visibility, live screencopy window card stacks, hover dwell, and wheel-cycle throttle. |
| `launchBounce` / `showUrgentHint` / `urgentOnNotification` | `bool` | `true` | Bounce animation on app launch and urgent alerts. |
| `launchBounceFrom` | `string` | `"dock"` | Which launches bounce: those started from the dock (`"dock"`), or also apps launched through GIO elsewhere, such as non-terminal apps from Omarchy's launcher or an app's Open With (`"anywhere"`, as on macOS; watches the session bus with `busctl`). Terminal entries, command keybindings and launches that bypass GIO through `uwsm-app` directly are not seen. |
| `urgentBounce` / `notificationBounce` | `string` | `"brief"` | How an icon bounces when a window asks for attention (Hyprland urgent, a failed task) and when its app sends a notification: `"brief"` (`attentionSeconds` of the dock being shown or peeking over a hidden dock's edge), `"once"` (one hop, like a macOS informational request), `"focus"` (until you switch to the app, like a macOS critical request), or `"off"` (still marked urgent). A window's request outranks a notification's, and a request never shortens one in progress. |
| `attentionHop` | `string` | `"same"` | `"high"` makes attention hops rise higher than launch hops, as on macOS. |
| `attentionSeconds` | `int` | `10` | How long a `"brief"` bounce lasts, in seconds of the dock being shown or peeking over a hidden dock's edge (`2–30`). |
| `hiddenBounce` | `string` | `"wait"` | While autohide keeps the dock hidden, attention bounces when the dock is next shown (`"wait"`), or the bouncing icon peeks over the screen edge without revealing the dock (`"peek"`, as on macOS). With `"peek"` a launch bounce peeks too and the Brief countdown runs while it peeks; `"wait"` does not replay a launch. |
| `showNotificationBadges` / `badgeStyle` / `badgePosition` / `badgeColor` | mixed | `true` / `"count"` / `"top-right"` / `"accent"` | Sticky notification counter/dot (`"accent"`, `"urgent"`, `"neutral"`), cleared on focus. |
| `urgentSound` / `urgentSoundName` | `bool` / `string` | `true` / `"bell"` | XDG sound theme alert playback (respects Do Not Disturb). |
| `pinnedFolders` / `appGroups` / `showRemovableDrives` / `warnUnsafeRemoval` | mixed | `[Downloads]` / `[]` / `true` / `true` | Folder stack pins, icon collections, USB drive icons, and unmounted-removal warnings.
