import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const base = new URL("../../", import.meta.url)
const plain = (v) => JSON.parse(JSON.stringify(v))
function module(file) {
  const ctx = vm.createContext({ console })
  vm.runInContext(readFileSync(new URL(file, base), "utf8"), ctx)
  return ctx
}
const DockModel = module("DockModel.js")
const DockPresets = module("DockPresets.js")
const DockLabels = module("DockLabels.js")
const ctx = vm.createContext({ console, DockModel, DockPresets, DockLabels,
  DockLayout: module("DockLayout.js"), DockMotion: module("DockMotion.js"), DockAttention: module("DockAttention.js"), DockLaunch: module("DockLaunch.js"),
  DockFloating: module("DockFloating.js"), Buttons: module("Buttons.js") })
// Run the actual QtObject function bodies, not a copy of preset application.
const qml = readFileSync(new URL("components/logic/DockConfigLogic.qml", base), "utf8")
vm.runInContext(qml.slice(qml.indexOf("QtObject {") + "QtObject {".length, qml.lastIndexOf("}")), ctx)

const expected = {
  // Every shipped look pins what its apps button opens: the Windows taskbar
  // its anchored Start panel, the others the Omarchy menu.
  "thepathless:ristretto": { layout: "dock", alignment: "center", autohide: true,
    intelligentAutohide: true, showMinimizedTiles: true, minimizeMode: "active", showAppsButton: true,
    appsButtonAction: "menu" },
  macOS: { layout: "dock", alignment: "center", autohide: true,
    intelligentAutohide: true, showMinimizedTiles: true, minimizeMode: "off", showAppsButton: true,
    appsButtonAction: "menu" },
  "Liquid Glass": { layout: "dock", alignment: "center", autohide: true,
    intelligentAutohide: true, showMinimizedTiles: true, minimizeMode: "off", showAppsButton: true,
    appsButtonAction: "menu" },
  Windows: { layout: "panel", alignment: "taskbar", autohide: false,
    intelligentAutohide: false, showMinimizedTiles: false, minimizeMode: "active", showAppsButton: true,
    appsButtonAction: "start" }
}
function root(config = {}) {
  // The real dock reads appsButtonAction off its shared state (Dock.qml); the
  // fake root gets the same read-only view so active detection is the same.
  const r = { floatingWatch: {}, writes: [], syncs: 0,
    sharedState: { appGrid: { mode: "menu" } },
    applyBlurRule() {}, syncVisibility() { this.syncs++ },
    saveConfig() { this.writes.push(plain(ctx.buildConfig(this, {}))) } }
  Object.defineProperty(r, "currentLook", { get: () => DockModel.pickLook(ctx.buildConfig(r, {})) })
  Object.defineProperty(r, "appsButtonAction", { get: () => r.sharedState.appGrid.mode })
  ctx.loadConfig(r, JSON.stringify(config))
  return r
}
function apply(r, name) {
  const p = r.presets.find((p) => p.name === name)
  assert.ok(p, `${name} is listed`)
  assert.equal(ctx.applyPreset(r, p.id), true)
  return p
}
function setup(r) {
  return Object.fromEntries(Object.keys(expected.Windows).map((key) => [key, r[key]]))
}
const preferences = { showTooltips: false, advancedTooltips: false, restoreWorkspace: "origin",
  restoreSlot: true, keepPointer: false, animations: "reduced", tooltipDelay: 1234,
  showNotificationBadges: false, perMonitorApps: false, screen: "test-output" }

for (const from of Object.keys(expected)) {
  for (const to of Object.keys(expected)) {
    test(`shipped transition ${from} -> ${to} establishes setup and preserves preferences`, () => {
      const r = root(preferences)
      apply(r, from)
      const p = apply(r, to)
      assert.deepEqual(setup(r), expected[to])
      const saved = r.writes.at(-1)
      for (const [key, value] of Object.entries(preferences)) assert.equal(saved[key], value, key)
      for (const [key, value] of Object.entries(expected[to])) assert.equal(saved[key], value, key)
      assert.equal(saved.clickToMinimize, expected[to].minimizeMode !== "off", "legacy mirror")
      assert.equal(ctx.activePresetId(r), p.id)
      assert.equal(r.syncs, 2)
      const reloaded = root(saved)
      assert.deepEqual(setup(reloaded), expected[to], "setup survives a config reload")
      assert.equal(ctx.activePresetId(reloaded), p.id)
    })
  }
}

test("each required setup key participates in active detection without locking the controls", () => {
  for (const name of Object.keys(expected)) {
    const r = root()
    const p = apply(r, name)
    for (const [key, value] of Object.entries(expected[name])) {
      const other = typeof value === "boolean" ? !value
        : key === "minimizeMode" ? "all" : key === "layout" ? "other"
        : key === "appsButtonAction" ? "grid" : "right"
      if (key === "appsButtonAction") r.sharedState.appGrid.mode = other
      else r[key] = other
      assert.equal(ctx.activePresetId(r), "", `${name}.${key} clears the active mark`)
      assert.equal(r[key], other, "active detection does not undo a user's adjustment")
      if (key === "appsButtonAction") r.sharedState.appGrid.mode = value
      else r[key] = value
      assert.equal(ctx.activePresetId(r), p.id, `${name}.${key} restored`)
    }
    r.showTooltips = !r.showTooltips
    r.advancedTooltips = !r.advancedTooltips
    r.restoreWorkspace = "origin"
    assert.equal(ctx.activePresetId(r), p.id, "optional preferences do not invalidate a preset")
    r.grain = 0.91
    assert.equal(ctx.activePresetId(r), "", "appearance still participates")
  }
})

test("saved presets stay look-only, win ties, and never inherit shipped setup by name", () => {
  const windows = DockPresets.merge([], DockModel.pickLook).find((p) => p.name === "Windows")
  const mine = { id: "preset_1", name: "My Windows", look: plain(windows.look), setup: expected.macOS }
  const r = root({ ...preferences, layout: "dock", alignment: "right", minimizeMode: "all", presets: [mine] })
  const before = setup(r)
  assert.equal(r.presets.find((p) => p.id === mine.id).setup, undefined, "legacy schema remains id/name/look")
  apply(r, mine.name)
  assert.deepEqual(setup(r), before, "applying a saved look does not move the dock or change behavior")
  assert.equal(ctx.activePresetId(r), mine.id, "saved tie wins even without Windows setup")
  apply(r, "Windows")
  assert.equal(ctx.activePresetId(r), mine.id, "saved tie also wins with matching setup")
  assert.deepEqual(plain(r.writes.at(-1).presets), [{ id: mine.id, name: mine.name, look: mine.look }])
  // A saved row that shadows the shipped name must not acquire its behavior.
  const collision = root({ layout: "panel", alignment: "left", minimizeMode: "all",
    presets: [{ ...mine, name: "macOS" }] })
  const beforeCollision = setup(collision)
  apply(collision, "macOS")
  assert.deepEqual(setup(collision), beforeCollision)
  assert.equal(ctx.activePresetId(collision), mine.id)
})

test("an untrusted runtime saved row cannot apply setup either", () => {
  const r = root()
  const p = { id: "preset_2", name: "Injected", look: DockModel.pickLook({}), setup: expected.Windows }
  r.presets = [p]
  const before = setup(r)
  apply(r, p.name)
  assert.deepEqual(setup(r), before)
  assert.equal(ctx.activePresetId(r), p.id)
})

test("transitions drive the actual click and minimized-tile policy without desktop actions", () => {
  function logic(file) {
    const source = readFileSync(new URL(file, base), "utf8")
    const scope = vm.createContext({})
    vm.runInContext(source.slice(source.indexOf("QtObject {") + "QtObject {".length, source.lastIndexOf("}")), scope)
    return scope
  }
  const windows = logic("components/logic/DockWindowLogic.qml")
  const style = logic("components/logic/DockStyleLogic.qml")
  const r = root()
  const first = { address: "0x1", appId: "test", title: "First" }
  const second = { address: "0x2", appId: "test", title: "Second" }
  let visible = [first], parked = [], actions = []
  Object.assign(r, {
    appLibrary: {}, urgentMap: {}, minimizedWindows: [first],
    entryForId: () => ({ appId: "test", running: true, windowList: visible.concat(parked) }),
    visibleWindows: () => visible, parkedWindows: () => parked,
    focusedIndex: () => visible.length ? 0 : -1, clearUrgentApp() {},
    stepWindow: () => visible[1] || null,
    minimizeToplevel: (address) => actions.push(["minimize", address]),
    focusWindowByAddress: (address) => actions.push(["focus", address]),
    // The real raiseFocused runs, so a raise is the z-order dispatch it sends.
    luaString: (value) => String(value),
    hyprDispatch: (lua) => {
      const raised = /alter_zorder\(\{ mode = "top", window = "address:([^"]+)"/.exec(lua)
      if (raised) actions.push(["raise", raised[1]])
    },
    restoreWindow: (win) => actions.push(["restore", win.address]),
    recentParked: () => parked[0], oldestParked: () => parked[0]
  })
  for (const name of ["Windows", "macOS", "thepathless:ristretto", "Windows", "macOS"]) {
    apply(r, name)
    actions = []
    visible = [first]
    windows.activate(r, "test")
    // macOS (minimize off) has nowhere to cycle to with one window, so the
    // click raises it; every other look parks it.
    assert.deepEqual(actions, name === "macOS" ? [["raise", first.address]] : [["minimize", first.address]], name)
    actions = []
    visible = [first, second]
    windows.activate(r, "test")
    assert.deepEqual(actions, name === "macOS" ? [["focus", second.address]] : [["minimize", first.address]], name)
    assert.equal(style.tileModel(r).length, name === "Windows" ? 0 : 1, `${name} separate minimized tiles`)
    // macOS (minimize off) reaches a parked sibling from the icon: the next
    // window in its cycle, restored onto this workspace.
    actions = []
    visible = [first]
    parked = [second]
    windows.activate(r, "test")
    assert.deepEqual(actions, name === "macOS" ? [["restore", second.address]] : [["minimize", first.address]], `${name} parked sibling`)
    actions = []
    visible = []
    parked = [first]
    windows.activate(r, "test")
    assert.deepEqual(actions, [["restore", first.address]], `${name} still restores a minimized app`)
    parked = []
  }
})

test("shipped active detection fails closed without required setup state; old saved callers still work", () => {
  const list = DockPresets.merge([], DockModel.pickLook)
  for (const p of list) assert.equal(DockPresets.activeId(list, p.look, DockModel.lookIncludes), "")
  const mine = { id: "preset_3", name: "Old saved", look: DockModel.pickLook({}) }
  assert.equal(DockPresets.activeId([mine], mine.look, DockModel.lookIncludes), mine.id)
})

test("attention bounce settings default to today's dock and round-trip", () => {
  const fresh = root()
  const keys = (r) => [r.urgentBounce, r.notificationBounce, r.attentionHop, r.attentionSeconds, r.hiddenBounce,
    r.launchBounceFrom]
  assert.deepEqual(keys(fresh), ["brief", "brief", "same", 10, "wait", "dock"])
  const set = root({ urgentBounce: "focus", notificationBounce: "once", attentionHop: "high", attentionSeconds: 5,
    hiddenBounce: "peek", launchBounceFrom: "anywhere" })
  const saved = plain(ctx.buildConfig(set, {}))
  assert.deepEqual(keys(saved), ["focus", "once", "high", 5, "peek", "anywhere"])
  assert.deepEqual(keys(root(saved)), ["focus", "once", "high", 5, "peek", "anywhere"])
})

test("hide delay and reveal area load clamped, default to today's dock and round-trip", () => {
  const fresh = root()
  assert.equal(fresh.hideDelay, 550)
  assert.equal(fresh.revealArea, "dock")
  const set = root({ hideDelay: 150.4, revealArea: "edge" })
  assert.equal(set.hideDelay, 150)
  assert.equal(set.revealArea, "edge")
  const saved = plain(ctx.buildConfig(set, {}))
  assert.equal(saved.hideDelay, 150)
  assert.equal(saved.revealArea, "edge")
  const odd = root({ hideDelay: 99999, revealArea: "everywhere" })
  assert.equal(odd.hideDelay, 2000)
  assert.equal(odd.revealArea, "dock")
  assert.equal(root({ hideDelay: -5 }).hideDelay, 0)
  assert.equal(root({ hideDelay: "fast" }).hideDelay, 550)
})

test("Liquid Glass config keys load clamped, default cleanly, and round-trip", () => {
  const fresh = root()
  assert.equal(fresh.glassStyle, "off")
  assert.equal(fresh.glassRefraction, 0.65)
  assert.equal(fresh.glassTint, 0.35)
  assert.equal(fresh.glassDynamic, true)
  const custom = root({ glassStyle: "liquid", surfaceGlass: 0.9, glassRefraction: 0.8, glassTint: 0.25, glassDynamic: false })
  assert.equal(custom.glassStyle, "liquid")
  assert.equal(custom.glassRefraction, 0.8)
  assert.equal(custom.glassTint, 0.25)
  assert.equal(custom.glassDynamic, false)
  const saved = plain(ctx.buildConfig(custom, {}))
  assert.equal(saved.glassStyle, "liquid")
  assert.equal(saved.glassRefraction, 0.8)
  assert.equal(saved.glassTint, 0.25)
  assert.equal(saved.glassDynamic, false)
  const clamped = root({ glassStyle: "unknown", glassRefraction: 4, glassTint: -1 })
  assert.equal(clamped.glassStyle, "off")
  assert.equal(clamped.glassRefraction, 1)
  assert.equal(clamped.glassTint, 0)
})

test("minimized windows in previews is off by default, on only for true, and round-trips", () => {
  assert.equal(root().minimizedInPreviews, false)
  assert.equal(root({ minimizedInPreviews: "yes" }).minimizedInPreviews, false)
  const set = root({ minimizedInPreviews: true })
  assert.equal(set.minimizedInPreviews, true)
  assert.equal(plain(ctx.buildConfig(set, {})).minimizedInPreviews, true)
  assert.equal(plain(ctx.buildConfig(root(), {})).minimizedInPreviews, false)
})
