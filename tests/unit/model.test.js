const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const { join } = require('node:path')
const vm = require('node:vm')
const { test } = require('node:test')

const model = vm.createContext({ console, Quickshell: { iconPath: () => '' } })
vm.runInContext(readFileSync(join(__dirname, '../../DockModel.js'), 'utf8'), model)
const plain = value => JSON.parse(JSON.stringify(value))
const library = {
  entryName: entry => entry.name,
  iconSource: name => ['ghostty', 'kitty', 'btop', 'firefox', 'antigravity', 'kitty-session'].includes(name)
    ? `file:///icons/${name}.svg` : 'file:///icons/application-x-executable.svg',
}
const rows = [
  { id: 'com.mitchellh.ghostty', name: 'Ghostty', icon: 'ghostty' },
  { id: 'kitty', name: 'Kitty', icon: 'kitty' },
  { id: 'btop', name: 'btop', icon: 'btop' },
  { id: 'firefox', name: 'Firefox', icon: 'firefox' },
  { id: 'antigravity', name: 'Antigravity', icon: 'antigravity' },
  { id: 'kitty-session', name: 'Kitty Session', icon: 'kitty-session' },
]
function entries(appId, host, cliApps = {}) {
  return model.buildEntries([], [{ appId, title: 'Window' }], rows, library,
    () => ({ address: 'abc', workspace: { name: '1' } }), '', {}, [], host, cliApps)
}

test('custom TUI app-id prefers btop over its hosting terminal', () => {
  const result = entries('org.omarchy.btop', { '0xabc': 'com.mitchellh.ghostty' })
  assert.equal(result.running[0].icon, 'file:///icons/btop.svg')
  assert.equal(result.running[0].appId, 'org.omarchy.btop')
  assert.equal(result.running[0].name, 'btop')
})
test('host mapping uses the actual emulator rather than the default terminal', () => {
  assert.equal(entries('org.omarchy.unknown-tui', { '0xabc': 'kitty' }).running[0].icon,
    'file:///icons/kitty.svg')
})
test('generic or unresolved CLI uses its known terminal only as icon fallback', () => {
  const generic = { ...library, iconSource: name => name === 'application-x-executable'
    ? 'file:///icons/application-x-executable.svg'
    : name === 'kitty' ? 'file:///icons/kitty.svg' : '' }
  const result = model.buildEntries([], [{ appId: 'unknown-tui', title: 'TUI' }], [], generic,
    () => ({ address: 'abc', workspace: { name: '1' } }), '', {}, [],
    { '0xabc': 'kitty' })
  assert.equal(result.running[0].icon, 'file:///icons/kitty.svg')
})
test('Antigravity CLI command alias resolves a nonblank product icon', () => {
  for (const id of ['agy', 'org.omarchy.agy', 'antigravity']) {
    assert.equal(entries(id, { '0xabc': 'com.mitchellh.ghostty' }).running[0].icon,
      'file:///icons/antigravity.svg')
    assert.equal(model.isAppMatch(id, 'antigravity.desktop'), true)
  }
  assert.equal(model.isAppMatch('unknown-agy-app', 'antigravity'), false)
  const result = model.buildEntries(['antigravity'], [{ appId: 'org.omarchy.agy', title: 'agy' }], rows,
    library, () => ({ address: 'abc', workspace: { name: '1' } }), '', {}, [],
    { '0xabc': 'com.mitchellh.ghostty' })
  assert.equal(result.pinned[0].running, true)
  assert.equal(result.pinned[0].icon, 'file:///icons/antigravity.svg')
})
test('CLI pin aliases find desktop entries and select the product identity', () => {
  const result = model.buildEntries(['agy', 'org.omarchy.btop'],
    [{ appId: 'org.omarchy.agy', title: 'agy' }, { appId: 'org.omarchy.btop', title: 'btop' }],
    rows, library, () => ({ address: 'abc', workspace: { name: '1' } }), '', {}, [],
    { '0xabc': 'com.mitchellh.ghostty' })
  assert.equal(result.pinned[0].name, 'Antigravity')
  assert.equal(result.pinned[0].running, true)
  assert.equal(result.pinned[0].icon, 'file:///icons/antigravity.svg')
  assert.equal(result.pinned[1].name, 'btop')
  assert.equal(result.pinned[1].running, true)
  assert.equal(result.pinned[1].icon, 'file:///icons/btop.svg')
})
test('recognized CLI descendant owns the terminal window and product icon', () => {
  const result = model.buildEntries(['btop', 'com.mitchellh.ghostty'],
    [{ appId: 'org.omarchy.btop', title: 'btop' }], rows, library,
    () => ({ address: 'abc', workspace: { name: '1' } }), '', {}, [],
    { '0xabc': 'com.mitchellh.ghostty' }, { '0xabc': 'btop' })
  assert.equal(result.pinned[0].running, true)
  assert.equal(result.pinned[0].icon, 'file:///icons/btop.svg')
  assert.equal(result.pinned[1].running, false)
  assert.equal(result.running.length, 0)
})
test('unrecognized CLI preserves the compositor identity and terminal fallback', () => {
  const result = entries('org.omarchy.unknown-tui', { '0xabc': 'kitty' })
  assert.equal(result.running[0].appId, 'org.omarchy.unknown-tui')
  assert.equal(result.running[0].icon, 'file:///icons/kitty.svg')
})
test('GUI application icon resolution is unchanged', () => {
  assert.equal(entries('firefox', {}).running[0].icon, 'file:///icons/firefox.svg')
})
test('unknown apps have a non-blank generic fallback', () => {
  assert.equal(entries('unknown-app', {}).running[0].icon,
    'file:///icons/application-x-executable.svg')
})
test('persisted array-like objects cannot amplify bounded collection reads', () => {
  const hostile = { length: 1e9, 0: { id: 'g', apps: [] } }
  assert.deepEqual(plain(model.boundAppGroups(hostile)), [])
  assert.deepEqual(plain(model.boundPinnedFolders(hostile)), [])
  assert.deepEqual(plain(model.boundAppGroups([{ id: 'g', apps: { length: 1e9 } }])),
    [{ id: 'g', name: 'Group', icon: 'folder', apps: [], cols: 3, before: '' }])
})
test('pins reject hostile array-like objects, nonstrings, and excessive IDs', () => {
  assert.deepEqual(plain(model.parsePinned('{"pinned":{"length":1000000000}}')), [])
  assert.deepEqual(plain(model.parsePinned(JSON.stringify(['btop.desktop', { appId: 'kitty' }, 7, 'btop', '__proto__', 'x'.repeat(513)]))), ['btop', '__proto__'])
  assert.equal(model.parsePinned(JSON.stringify(Array.from({ length: 1000 }, (_, i) => `app${i}`))).length, 256)
})
test('TUI app-id launch wrapper is scoped to the two requested CLI products', () => {
  assert.equal(model.isKnownCli('agy'), true)
  assert.equal(model.isKnownCli('org.omarchy.agy'), true)
  assert.equal(model.isKnownCli('antigravity'), true)
  assert.equal(model.isKnownCli('btop'), true)
  assert.equal(model.isKnownCli('org.omarchy.btop'), true)
  assert.equal(model.isKnownCli('org.omarchy.btop-alt'), true)
  // Anything else keeps its normal launch path, whatever its terminal flag says.
  for (const id of ['htop', 'neovim', 'kitty', 'org.omarchy.unknown-tui', '', 'kitty-session'])
    assert.equal(model.isKnownCli(id), false, id)
})
test('notification alias ids live in one place and cover the CLI spellings', () => {
  assert.deepEqual(plain(model.notificationAliasIds('antigravity')),
    ['antigravity', 'antigravity', 'agy', 'org.omarchy.agy'])
  assert.deepEqual(plain(model.notificationAliasIds('agy')), ['agy', 'antigravity', 'agy', 'org.omarchy.agy'])
  assert.deepEqual(plain(model.notificationAliasIds('btop')), ['btop', 'btop', 'org.omarchy.btop'])
  assert.deepEqual(plain(model.notificationAliasIds('org.omarchy.btop')),
    ['org.omarchy.btop', 'btop', 'org.omarchy.btop'])
  // Non-CLI ids are untouched: no invented aliases.
  assert.deepEqual(plain(model.notificationAliasIds('firefox')), ['firefox'])
  assert.deepEqual(plain(model.notificationAliasIds('')), [''])
})
test('known CLI notifications match the pinned product app, not its host terminal', () => {
  for (const app of ['org.omarchy.agy', 'agy', 'Antigravity']) {
    const entries = [{ appId: 'antigravity', pinned: true }, { appId: 'com.mitchellh.ghostty', pinned: true }]
    assert.deepEqual(plain(model.notificationCounts(entries, rows, [{ app }])), { antigravity: 1 })
  }
  assert.deepEqual(plain(model.notificationCounts([{ appId: 'btop', pinned: true }], rows,
    [{ app: 'org.omarchy.btop' }])), { btop: 1 })
  assert.deepEqual(plain(model.notificationCounts([{ appId: 'btop', pinned: true }], rows,
    [{ app: 'btop' }])), { btop: 1 })
  assert.deepEqual(plain(model.notificationCounts([{ appId: 'antigravity', pinned: true },
    { appId: 'com.mitchellh.ghostty', pinned: true }], rows,
    [{ app: 'org.omarchy.agy' }])), { antigravity: 1 })
})
test('badges count snapshots per matching entry and clear on replacement/removal', () => {
  const apps = [{ appId: 'firefox', name: 'Firefox', pinned: true },
    { appId: 'btop', name: 'btop', pinned: false }]
  const notices = [{ app: 'Firefox', appIcon: 'firefox' }, { app: 'Firefox' }, { app: 'btop' }]
  // Unpinned entries count too: display gating moved to the UI.
  assert.deepEqual(plain(model.notificationCounts(apps, rows, notices)), { firefox: 2, btop: 1 })
  assert.deepEqual(plain(model.notificationCounts(apps, rows, notices.slice(0, 1))), { firefox: 1 })
  assert.deepEqual(plain(model.notificationCounts(apps, rows, [{ app: 'Other' }])), {})
  assert.deepEqual(plain(model.notificationCounts(apps, rows, [])), {})
  assert.deepEqual(plain(model.notificationCounts(apps, rows, 'not-an-array')), {})
})
test('grouped entries count even when unpinned (steam-in-folder badge fix)', () => {
  // Live IPC shape: steam lives in grouped with pinned:false.
  const grouped = [{ id: 'steam', appId: 'steam', pinned: false, running: true,
    windowList: [{ address: '0x1', title: 'Steam', appId: 'steam' }] }]
  assert.deepEqual(plain(model.notificationCounts(grouped, rows,
    [{ app: 'steam', summary: 'Download complete' }])), { steam: 1 })
  // The 512-row bound survives the gate removal.
  assert.deepEqual(plain(model.notificationCounts(grouped, rows,
    Array.from({ length: 600 }, () => ({ app: 'steam' })))), { steam: 512 })
})
test('sticky badge helpers bump, clear, and sum by alias without mutating input', () => {
  const base = { steam: 2 }
  assert.deepEqual(plain(model.bumpNotificationCounts(base, ['steam', 'steam', 'btop'], 1)),
    { steam: 3, btop: 1 })
  assert.deepEqual(plain(model.bumpNotificationCounts(base, [], 1)), { steam: 2 })
  assert.deepEqual(plain(model.bumpNotificationCounts(base, ['x'], 0)), { steam: 2 })
  assert.deepEqual(plain(model.bumpNotificationCounts(base, ['x'], -3)), { steam: 2 })
  assert.deepEqual(plain(model.bumpNotificationCounts(null, ['x'], 2)), { x: 2 })
  assert.deepEqual(base, { steam: 2 })

  // Clearing drops every spelling the app may be filed under.
  const cli = { btop: 1, 'org.omarchy.btop': 2, agy: 3, other: 4 }
  assert.deepEqual(plain(model.clearNotificationCounts(cli, 'org.omarchy.btop')),
    { agy: 3, other: 4 })
  assert.deepEqual(plain(model.clearNotificationCounts(cli, 'agy')),
    { btop: 1, 'org.omarchy.btop': 2, other: 4 })
  assert.deepEqual(cli, { btop: 1, 'org.omarchy.btop': 2, agy: 3, other: 4 })

  // Folder totals sum members via aliases, each spelling once.
  assert.equal(model.groupBadgeTotal(['btop', 'org.omarchy.btop', 'steam'], cli), 3)
  assert.equal(model.groupBadgeTotal(['agy'], cli), 3)
  assert.equal(model.groupBadgeTotal([], cli), 0)
  assert.equal(model.groupBadgeTotal(['missing'], cli), 0)
  assert.equal(model.groupBadgeTotal(null, cli), 0)
})
test('row keys dedupe by timestamp/id and fingerprint watcher fallback rows', () => {
  assert.equal(model.notificationRowKey({ timestamp: 5, id: 'x' }), '5-x')
  assert.equal(model.notificationRowKey({ timestamp: 5, id: 'x', body: 'hi' }), '5-x')
  // Fallback rows carry neither field: identical content is one row.
  assert.equal(model.notificationRowKey({ app: 'steam', summary: 's', body: 'b' }),
    model.notificationRowKey({ app: 'steam', summary: 's', body: 'b' }))
  assert.notEqual(model.notificationRowKey({ app: 'steam', summary: 's', body: 'b' }),
    model.notificationRowKey({ app: 'steam', summary: 's', body: 'c' }))
  assert.equal(model.notificationRowKey(null), '')
})
test('badge state round-trips counts and seen keys, bounded both ways', () => {
  const counts = { steam: 2, btop: 1 }
  const seen = ['5-x', '6-y']
  const round = model.parseBadgeState(model.serializeBadgeState(counts, seen))
  assert.deepEqual(plain(round.counts), counts)
  assert.deepEqual(plain(round.seenOrder), seen)
  assert.deepEqual(plain(round.seenKeys), { '5-x': true, '6-y': true })

  // Counts clamp and drop junk; seen keys dedupe and cap.
  const big = { clamped: 100000, negative: -2, nan: NaN }
  for (let i = 0; i < model.MAX_BADGE_IDS + 50; i++) big['id' + i] = i
  const out = model.parseBadgeState(model.serializeBadgeState(big,
    Array.from({ length: model.MAX_BADGE_SEEN + 50 }, (_, i) => 'k' + i)))
  assert.equal(Object.keys(out.counts).length, model.MAX_BADGE_IDS)
  assert.equal(out.counts.clamped, model.MAX_BADGE_COUNT)
  assert.equal(out.counts.negative, undefined)
  assert.equal(out.counts.nan, undefined)
  assert.equal(out.seenOrder.length, model.MAX_BADGE_SEEN)
  assert.equal(new Set(out.seenOrder).size, out.seenOrder.length)

  // Duplicates collapse on the way in.
  assert.deepEqual(plain(model.parseBadgeState(
    model.serializeBadgeState({}, ['a', 'a', 'b', 'a'])).seenOrder), ['a', 'b'])

  // Keys are capped in length so hostile ids cannot bloat the file.
  assert.equal(Object.keys(model.parseBadgeState(
    model.serializeBadgeState({ ['x'.repeat(500)]: 1 }, [])).counts)[0].length,
    model.MAX_BADGE_KEY)
})
test('badge state parses junk as empty and never throws', () => {
  for (const junk of ['', '   ', 'not json', '[1,2]', '"str"', 'null', '123',
    '{"counts": [1]}', '{"counts": {"a": "x"}}', '{"seen": "nope"}']) {
    const out = model.parseBadgeState(junk)
    assert.deepEqual(plain(out.counts), {})
    assert.deepEqual(plain(out.seenOrder), [])
    assert.deepEqual(plain(out.seenKeys), {})
  }
  // Over-cap input is refused whole, like every other capped read.
  const huge = '{"counts":{' + Array.from({ length: 5000 }, (_, i) => `"i${i}":1`).join(',') + '}}'
  assert.deepEqual(plain(model.parseBadgeState(huge).counts), {})
})
test('PWA notification badge is not also attributed to its browser', () => {
  const apps = [{ appId: 'firefox', name: 'Firefox', pinned: true },
    { appId: 'chrome-web.whatsapp.com__-Default', name: 'WhatsApp', pinned: true }]
  assert.deepEqual(plain(model.notificationCounts(apps, rows,
    [{ app: 'Firefox', body: 'https://web.whatsapp.com/ message' }])),
    { 'chrome-web.whatsapp.com__-Default': 1 })
})
test('Omarchy 4.5+ stripped-body web notification attributes to WhatsApp Web and suppresses Helium', () => {
  const apps = [{ appId: 'helium', name: 'Helium', pinned: true },
    { appId: 'chrome-web.whatsapp.com__-Default', name: 'WhatsApp', pinned: true }]
  assert.deepEqual(plain(model.notificationCounts(apps, rows, [{
    app: 'Helium',
    appIcon: '',
    summary: 'Sender',
    body: 'Call me',
    rawBody: '<a href="https://web.whatsapp.com/">web.whatsapp.com</a>\n\nCall me',
    source: 'web.whatsapp.com',
    groupKey: 'web:web.whatsapp.com',
  }])), { 'chrome-web.whatsapp.com__-Default': 1 })
  // Even without rawBody (only source/groupKey) or renamed pin matched via StartupWMClass:
  const renamedPin = [{ appId: 'helium', name: 'Helium', pinned: true }, { appId: 'Messages', name: 'Messages', pinned: true }]
  const renamedRows = [{ id: 'Messages', name: 'Messages', startupClass: 'chrome-web.whatsapp.com__-Default' }]
  assert.deepEqual(plain(model.notificationCounts(renamedPin, renamedRows, [{
    app: 'Helium', summary: 'Sender', body: 'Call me', source: 'web.whatsapp.com', groupKey: 'web:web.whatsapp.com',
  }])), { Messages: 1 })
})
test('UTF-8 byte ceiling counts surrogate pairs as four bytes', () => {
  assert.equal(model.readCapped('😀', 4), '😀')
  assert.equal(model.readCapped('😀', 3), '')
  assert.equal(model.readCapped('é', 2), 'é')
  assert.equal(model.readCapped('é', 1), '')
})
test('groups and folders retain their collection ceilings', () => {
  assert.equal(model.boundAppGroups(Array.from({ length: 100 }, (_, i) => ({ id: `g${i}` }))).length, 32)
  assert.equal(model.boundPinnedFolders(Array.from({ length: 100 }, () => ({ path: '/tmp' }))).length, 12)
})
test('presets include classic/long divider geometry and reject nonscalar look values', () => {
  const look = plain(model.pickLook({ dividerGeometry: 'long', hoverEffect: 'glow', bgColor: {}, iconSize: Infinity }))
  assert.equal(look.dividerGeometry, 'long')
  assert.equal(look.hoverEffect, 'glow')
  assert.equal(look.bgColor, 'theme')
  assert.equal(look.iconSize, 0)
  assert.deepEqual(plain(model.boundPresets({ length: 1e9 })), [])
})
test('three apps under one reverse-DNS vendor pin as three entries (issue #76)', () => {
  // The reported symptom, at the level it was seen: three products of one
  // vendor, three pins, one window each - not one pin with three windows.
  const ids = ['ai.storyteller.wordcraft', 'ai.storyteller.gridcraft', 'ai.storyteller.pdfcraft']
  const vendorRows = ids.map((id) => ({ id, name: id.split('.').pop(), icon: id }))
  const vendorLibrary = { entryName: (e) => e.name, iconSource: (n) => `file:///icons/${n}.svg` }
  const result = model.buildEntries(ids, ids.map((id) => ({ appId: id, title: 'Window' })), vendorRows,
    vendorLibrary, (tl) => ({ address: `0x${tl.appId}`, workspace: { name: '1' } }), '', {}, [], {}, {})
  assert.deepEqual(plain(result.pinned.map((e) => [e.appId, e.windowList.length, e.icon])),
    ids.map((id) => [id, 1, `file:///icons/${id}.svg`]))
})
test('ungroup retains application order without duplicating existing pins', () => {
  const row = [{ kind: 'group', id: 'g', group: { apps: ['kitty', 'firefox'] } },
    { kind: 'app', appId: 'firefox' }]
  assert.deepEqual(plain(model.ungroupRow(row, 'g')), [
    { kind: 'app', appId: 'kitty' }, { kind: 'app', appId: 'firefox' },
  ])
})
test('a pin claims a running app by id, by spelling, or by the class its entry claims', () => {
  // The decision itself, not the model it ends up in: same id, the same app
  // under another spelling (isAppMatch), and StartupWMClass compared lowercased
  // on the window side because a window class is reported in any case.
  // "Inbox" shares no token with the window class, so only the class itself can
  // claim that window - which is what makes each case below about one rule.
  assert.equal(model.pinClaimsWindow('foot', 'foot', ''), true)
  assert.equal(model.pinClaimsWindow('hermes', 'com.nousresearch.hermes', ''), true)
  assert.equal(model.pinClaimsWindow('Inbox', 'chrome-mail.google.com__-Default', 'chrome-mail.google.com__-default'), true)
  assert.equal(model.pinClaimsWindow('Inbox', 'CHROME-MAIL.GOOGLE.COM__-DEFAULT', 'chrome-mail.google.com__-default'), true)
  // A pin claims no window when its entry claims no class, and never another
  // app's window class, however similar the class looks.
  assert.equal(model.pinClaimsWindow('Inbox', 'chrome-mail.google.com__-Default', ''), false)
  assert.equal(model.pinClaimsWindow('Inbox', 'chrome-calendar.google.com__-Default', 'chrome-mail.google.com__-default'), false)
  assert.equal(model.pinClaimsWindow('', 'anything', ''), false)
})

test('a startup class claims exactly its own window class, not its neighbours', () => {
  // "Inbox" matches neither window class on its own, so the pinned tile can
  // only be holding the window its entry's StartupWMClass names.
  const webRows = [{ id: 'Inbox', name: 'Inbox', icon: 'gmail', startupClass: 'chrome-mail.google.com__-Default',
    execString: 'omarchy-launch-webapp "https://mail.google.com/"' }]
  const result = model.buildEntries(['Inbox'], [
    { appId: 'chrome-mail.google.com__-Default', title: 'Inbox', address: '1' },
    { appId: 'chrome-calendar.google.com__-Default', title: 'Calendar', address: '2' },
  ], webRows, library, top => ({ address: top.address, workspace: { name: '1' } }), '', {}, [], {}, {})
  assert.deepEqual(plain(result.pinned[0].windowList.map(window => window.title)), ['Inbox'])
  assert.deepEqual(plain(result.running.map(item => item.appId)), ['chrome-calendar.google.com__-Default'])
})

test('pinned web app claims its window through the desktop StartupWMClass', () => {
  const webRows = [{ id: 'Gmail', name: 'Gmail', icon: 'gmail', startupClass: 'chrome-mail.google.com__-Default',
    execString: 'omarchy-launch-webapp "https://mail.google.com/"' }]
  const result = model.buildEntries(['Gmail'], [{ appId: 'chrome-mail.google.com__-Default', title: 'Inbox - Gmail' }],
    webRows, library, () => ({ address: 'abc', workspace: { name: '1' } }), '', {}, [], {}, {})
  assert.equal(result.pinned[0].running, true)
  assert.equal(result.pinned[0].windows, 1)
  assert.equal(result.running.length, 0)
})

test('Steam games keep their own identity and never supply Steam client metadata', () => {
  const marvel = { id: 'Marvel Rivals', name: 'Marvel Rivals', icon: 'steam_icon_2767030' }
  const steam = { id: 'com.valvesoftware.Steam', name: 'Steam' }
  assert.equal(model.entryFor([marvel, steam], 'steam'), steam)
  assert.equal(model.entryFor([marvel, steam], 'steam_app_2767030'), marvel)
  assert.equal(model.entryFor([marvel, steam], 'steam_app_2357570'), null)
  assert.equal(model.isAppMatch('steam', 'steam_app_2357570'), false)
  assert.equal(model.isAppMatch('steam_app_2767030', 'steam_app_2357570'), false)
  assert.equal(model.isAppMatch('steam_app_2357570', 'steam_icon_2357570'), true)
})

test('a Steam shortcut pin owns only the windows for its game ID', () => {
  const result = model.buildEntries(['Marvel Rivals'], [
    { appId: 'steam_app_2357570', title: 'Overwatch', address: '1' },
    { appId: 'steam_app_2767030', title: 'Marvel Rivals', address: '2' },
    { appId: 'steam', title: 'Steam', address: '3' },
  ], [
    { id: 'Marvel Rivals.desktop', name: 'Marvel Rivals', exec: 'flatpak run com.valvesoftware.Steam steam://rungameid/2767030' },
    { id: 'com.valvesoftware.Steam.desktop', name: 'Steam' },
  ], library, top => ({ address: top.address }), '', {}, [])
  assert.deepEqual(plain(result.pinned[0].windowList.map(window => window.appId)), ['steam_app_2767030'])
  assert.deepEqual(plain(result.running.map(item => [item.appId, item.name])),
    [['steam_app_2357570', 'Overwatch'], ['steam', 'Steam']])
})

test('a running app that is not pinned resolves through its entry StartupWMClass', () => {
  const prusa = { id: 'com.prusa3d.PrusaSlicer', name: 'PrusaSlicer', icon: 'PrusaSlicer', startupClass: 'prusa-slicer' }
  const art = { entryName: e => e.name, iconSource: n => `file:///icons/${n}.svg` }
  const result = model.buildEntries([], [{ appId: 'prusa-slicer', title: 'Untitled' }], [prusa], art,
    () => ({ address: 'abc', workspace: { name: '1' } }), '', {}, [], {}, {})
  assert.deepEqual(plain(result.running.map(e => [e.appId, e.name, e.icon])),
    [['prusa-slicer', 'PrusaSlicer', 'file:///icons/PrusaSlicer.svg']])
})

test('StartupWMClass lookup keeps exact desktop ids first and needs the whole class', () => {
  const alias = { id: 'AlloyWorkbench', name: 'Alloy Workbench', startupClass: 'cad-window' }
  const exact = { id: 'cad-window', name: 'CAD Window' }
  assert.equal(model.entryFor([alias, exact], 'cad-window'), exact)
  assert.equal(model.entryFor([alias], 'CAD-Window'), alias)
  assert.equal(model.entryFor([{ entry: alias }], 'cad-window'), alias)
  assert.equal(model.entryFor([alias], 'cad-window-helper'), null)
  assert.equal(model.entryFor([{ id: 'AlloyWorkbench', startupClass: '' }], ''), null)
})
