// The dock's state that does not need Quickshell: where it sits, which apps it
// shows, and which window a click brings forward.

var POSITIONS = ["top", "bottom", "left", "right"]

function normalizePosition(value) {
  var position = String(value || "").trim().toLowerCase()
  return POSITIONS.indexOf(position) >= 0 ? position : "bottom"
}

function isVertical(position) {
  var normalized = normalizePosition(position)
  return normalized === "left" || normalized === "right"
}

function normalizeId(value) {
  var id = String(value || "").trim()
  if (id.slice(-8) === ".desktop") id = id.slice(0, -8)
  return id
}

function pinnedIds(dockConfig, defaultsConfig) {
  var source = dockConfig && Array.isArray(dockConfig.pinned) ? dockConfig.pinned
    : (defaultsConfig && Array.isArray(defaultsConfig.pinned) ? defaultsConfig.pinned : [])
  var ids = []
  for (var i = 0; i < source.length; i++) {
    var id = normalizeId(source[i])
    if (id && ids.indexOf(id) === -1) ids.push(id)
  }
  return ids
}

// Ordinary windows can be task-switcher entries even without a launcher.
// Temporary workspaces and Omarchy's own unregistered agent helper stay out.
function isDockWindow(window) {
  if (!window || !window.key) return false
  if (window.minimized === true) return true
  if (!(window.workspaceId >= 1) || window.mapped === false) return false
  return window.hasEntry || (!window.hidden && window.appId !== "org.omarchy.agent")
}

function windowAppIds(waylandAppId, client) {
  var ipc = client || {}
  return [waylandAppId, ipc.class, ipc.initialClass].reduce(function(ids, candidate) {
    var id = String(candidate || "").trim()
    if (id && !ids.includes(id)) ids.push(id)
    return ids
  }, [])
}

function unregisteredKey(appId, address, title) {
  if (appId) return "window:" + appId.toLowerCase()
  var name = iconSlug(title)
  if (name) return "window-title:" + name
  return address ? "window-address:" + address : ""
}

function canRememberWindow(key) {
  return typeof key === "string" && key.length <= 200
    && (key.startsWith("window:") || key.startsWith("window-title:"))
}

function safeIconName(value) {
  return /^[a-z0-9][a-z0-9._-]{0,159}$/i.test(value) ? value : ""
}

function windowPinExecutable(value) {
  var path = typeof value === "string" ? value : ""
  if (!path.startsWith("/") || path.length > 4096 || /[\u0000-\u001f]/.test(path)
      || path.startsWith("/tmp/") || path.startsWith("/proc/") || path.startsWith("/dev/")
      || path.startsWith("/run/") || path.endsWith(" (deleted)")) return ""
  var program = path.split("/").pop().toLowerCase()
  return /^(?:bash|sh|dash|zsh|fish|env|node|electron|python[0-9.]*|java|flatpak|bwrap|chromium|chrome|firefox|brave|msedge|vivaldi|wine(?:64)?|wine-preloader)$/.test(program)
    ? "" : path
}

function pinnedWindowApps(value) {
  var pins = Object.create(null)
  if (!value || typeof value !== "object" || Array.isArray(value)) return pins
  Object.keys(value).slice(0, 100).forEach(function(key) {
    var pin = value[key]
    if (!canRememberWindow(key) || !pin || typeof pin !== "object") return
    var ids = Array.isArray(pin.appIds) ? pin.appIds.slice(0, 4).filter(function(id) {
      return typeof id === "string" && id.length <= 180
    }) : []
    pins[key] = {
      name: typeof pin.name === "string" ? pin.name.slice(0, 180) : "",
      appIds: ids,
      executable: windowPinExecutable(pin.executable)
    }
  })
  return pins
}

function iconSlug(value) {
  return String(value || "").slice(0, 180).normalize("NFKD")
    .replace(/[\u0300-\u036f]/g, "").toLowerCase()
    .replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "")
}

function iconNameKey(value) {
  return iconSlug(value).replace(/-/g, "")
}

function addIconName(names, candidate) {
  if (safeIconName(candidate) && !names.includes(candidate)) names.push(candidate)
}

var domainSuffix = /^(?:[a-z]{2}|com|org|net|edu|gov|app|dev|cloud|site|online|tech|xyz)$/
var countryDomainQualifier = /^(?:ac|co|com|edu|gov|net|org)$/

function domainName(value) {
  var host = String(value || "").toLowerCase().replace(/^www\./, "")
  var labels = host.split(".")
  if (labels.length < 2 || !domainSuffix.test(labels[labels.length - 1])) return ""
  return /^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$/.test(host)
    ? host : ""
}

function domainHints(value, includeBareHost) {
  var text = String(value || "").slice(0, 2048)
  var hosts = []
  // Read only the hostname. URLs are never handed to the icon loader.
  var urls = /https?:\/\/([a-z0-9.-]+)(?=[:/\s?#"']|$)/ig
  var match
  while (hosts.length < 3 && (match = urls.exec(text))) {
    var found = domainName(match[1])
    if (found && !hosts.includes(found)) hosts.push(found)
  }

  if (includeBareHost) {
    var bare = text.replace(/^(?:chrome|chromium|brave|msedge|vivaldi)-/i, "").split("__", 1)[0]
    var host = domainName(bare)
    if (host && !hosts.includes(host)) hosts.push(host)
  }
  return hosts
}

function domainIdentity(host) {
  var labels = host.split(".")
  var country = labels[labels.length - 1].length === 2
  var group = country && labels.length > 2 && countryDomainQualifier.test(labels[labels.length - 2]) ? 3 : 2
  return { base: labels.slice(-group).join("."), name: labels[labels.length - group] }
}

function iconLookupHints(appIds, titles, command) {
  var exact = []
  var inferred = []
  var names = []
  var hosts = domainHints(command, false)

  function addName(value) {
    var slug = iconSlug(value)
    if (!slug || names.includes(slug)) return
    names.push(slug)
    addIconName(inferred, slug)
    addIconName(inferred, slug.replace(/-/g, ""))
    addIconName(inferred, slug.replace(/-/g, "_"))
  }

  function addHosts(value, allowBare) {
    domainHints(value, allowBare).forEach(function(host) {
      if (!hosts.includes(host)) hosts.push(host)
    })
  }

  for (var i = 0; i < appIds.length; i++) {
    var id = String(appIds[i] || "").slice(0, 180)
    addIconName(exact, id)
    addIconName(exact, id.toLowerCase())
    addHosts(id, true)
    var labels = id.split(".")
    // Reverse-DNS IDs such as com.example.App usually end in the app name.
    if (labels.length >= 3 && domainSuffix.test(labels[0].toLowerCase())) addName(labels[labels.length - 1])
    else if (labels.length === 1) addName(id)
  }

  var titleNames = []
  for (var j = 0; j < titles.length; j++) {
    var title = String(titles[j] || "").slice(0, 180)
    addHosts(title, true)
    var chunks = title.split(/\s+(?:[-–—|·]|:)\s+|:\s+/).slice(0, 4)
    titleNames.push(title, chunks[chunks.length - 1], chunks[0])
  }

  var domains = []
  var domainIcons = []
  hosts.forEach(function(host) {
    var identity = domainIdentity(host)
    if (!domains.includes(host)) domains.push(host)
    if (!domains.includes(identity.base)) domains.push(identity.base)
    addIconName(domainIcons, host)
    addIconName(domainIcons, identity.base)
    addIconName(domainIcons, identity.base.replace(/\./g, "-"))
    addIconName(domainIcons, identity.name)
  })
  titleNames.forEach(addName)

  return { exact: exact, names: names, domains: domains, inferred: domainIcons.concat(inferred) }
}

// Minimizing moves a window to this special workspace, and the dock brings it
// back.
var MINIMIZED_WORKSPACE = "special:minimized"

function isMinimizedWorkspace(name) {
  return String(name || "") === MINIMIZED_WORKSPACE
}

// A terminal app's window carries the app id its launcher gave the terminal,
// which no desktop entry names as its class. The entry that passes that app id
// claims it, and so does a terminal entry for the command Omarchy's TUI
// launcher named it after (org.omarchy.nvim for nvim). Entries are
// { id, execString, command, runInTerminal }.
function claimingEntryId(appId, entries) {
  var id = String(appId || "")
  if (!id) return ""
  var list = entries || []
  var flag = "--app-id=" + id
  for (var i = 0; i < list.length; i++) {
    var words = String(list[i].execString || "").split(/\s+/)
    if (words.indexOf(flag) >= 0) return list[i].id
  }
  if (id.indexOf("org.omarchy.") !== 0) return ""
  var command = id.slice("org.omarchy.".length)
  for (var j = 0; j < list.length; j++) {
    var program = String((list[j].command || [])[0] || "")
    if (list[j].runInTerminal && program.slice(program.lastIndexOf("/") + 1) === command) return list[j].id
  }
  return ""
}

// The launcher's Terminal and Browser open the default terminal and browser,
// whose windows carry that app's own id. A pinned Terminal or Browser claims
// the windows of any app in its category, unless that app is pinned itself.
var STAND_INS = [
  { id: "omarchy-terminal", category: "TerminalEmulator" },
  { id: "omarchy-browser", category: "WebBrowser" }
]

function standInKey(key, categories, pinned) {
  var pins = pinned || []
  if (pins.indexOf(key) >= 0) return key
  for (var i = 0; i < STAND_INS.length; i++) {
    var standIn = STAND_INS[i]
    if (key !== standIn.id && pins.indexOf(standIn.id) >= 0 && (categories || []).indexOf(standIn.category) >= 0)
      return standIn.id
  }
  return key
}

// Pinned apps come first, in pin order, whether or not they run. Running apps
// that are not pinned follow in the order their first window appeared. Each
// window is { key, hasEntry, workspaceId, ... } where key is the desktop id of
// the entry that claims it.
function buildItems(pinned, windows) {
  var items = []
  var byKey = Object.create(null)

  function itemFor(key, isPinned) {
    if (!byKey[key]) {
      byKey[key] = { key: key, pinned: isPinned, windows: [] }
      items.push(byKey[key])
    }
    return byKey[key]
  }

  for (var i = 0; i < (pinned || []).length; i++) {
    if (pinned[i]) itemFor(pinned[i], true)
  }

  for (var j = 0; j < (windows || []).length; j++) {
    var window = windows[j]
    if (isDockWindow(window)) itemFor(window.key, false).windows.push(window)
  }

  return items
}

function minimizedFromWorkspace(tags) {
  for (var i = 0; i < (tags || []).length; i++) {
    var match = /^omarchy-minimized-from-([1-9][0-9]*)$/.exec(tags[i])
    if (match) return Number(match[1])
  }
  return -1
}

function itemsInWorkspace(items, workspaceId, monitorName) {
  return items.reduce(function(visible, item) {
    var windows = item.windows.filter(function(window) {
      if (window.minimized) return workspaceId >= 1 && window.minimizedFrom === workspaceId
      return window.workspaceId === workspaceId || (!!monitorName && window.stickyMonitor === monitorName)
    })
    if (item.pinned || windows.length > 0)
      visible.push({ key: item.key, pinned: item.pinned, windows: windows })
    return visible
  }, [])
}

// Resolve a visual insertion against the next visible neighbor, leaving the
// order of applications hidden by the workspace filter intact.
function globalInsertionIndex(order, key, index, visibleKeys) {
  if (!visibleKeys) return index
  var visible = visibleKeys.filter(function(other) { return other !== key })
  var remaining = order.filter(function(other) { return other !== key })
  if (!visible.length) return remaining.length
  if (index >= visible.length) return remaining.indexOf(visible[visible.length - 1]) + 1
  var next = remaining.indexOf(visible[Math.max(index, 0)])
  return next < 0 ? remaining.length : next
}

// Puts the items in the dock's own order, which the dock keeps for the
// session: an app keeps its slot while it stays in the dock, and an app that
// joins goes at the end. Items the order does not know yet follow in the order
// buildItems gave them.
function orderItems(items, order) {
  var byKey = Object.create(null)
  for (var i = 0; i < (items || []).length; i++) byKey[items[i].key] = items[i]
  var result = []
  var placed = Object.create(null)
  for (var j = 0; j < (order || []).length; j++) {
    var key = order[j]
    if (byKey[key] && !placed[key]) {
      result.push(byKey[key])
      placed[key] = true
    }
  }
  for (var k = 0; k < (items || []).length; k++) {
    if (!placed[items[k].key]) result.push(items[k])
  }
  return result
}

// The order with key moved to index, counted once key has left its old slot.
function orderWithKeyAt(order, key, index) {
  var keys = (order || []).filter(function(other) { return other !== key })
  keys.splice(Math.max(0, Math.min(keys.length, index)), 0, key)
  return keys
}

// Where a dragged icon lands: its own slot moved by however many slots the
// pointer has travelled, kept within the dock.
function dropIndex(fromIndex, offset, slotSize, count) {
  if (count <= 0 || !(slotSize > 0)) return fromIndex
  var target = fromIndex + Math.round(offset / slotSize)
  return Math.max(0, Math.min(count - 1, target))
}

// The pins to save for the dock's order: the pinned apps in that order, then
// pins the dock is not showing, because their app is not installed, as they
// were. pinned holds the pinned desktop ids as keys.
function pinsInOrder(order, pinned, allPinned) {
  var result = (order || []).filter(function(key) { return pinned[key] === true })
  for (var i = 0; i < (allPinned || []).length; i++) {
    if (result.indexOf(allPinned[i]) === -1 && (order || []).indexOf(allPinned[i]) === -1) result.push(allPinned[i])
  }
  return result
}

// The window a click on an app brings forward. Windows on the workspace in
// front of the user come first, then minimized ones, which come back to it,
// and only then those on other workspaces. Clicking again while one of them
// is focused moves on to the next in that order. Windows are
// { workspaceId, minimized, activated }.
function pickWindow(windows, workspaceId) {
  var list = windows || []
  if (list.length === 0) return -1

  function rank(window) {
    if (window.minimized) return 1
    return window.workspaceId === workspaceId ? 0 : 2
  }

  var order = list.map(function(window, index) { return index })
  order.sort(function(a, b) { return rank(list[a]) - rank(list[b]) || a - b })

  for (var i = 0; i < order.length; i++) {
    if (list[order[i]].activated) return order[(i + 1) % order.length]
  }
  return order[0]
}


// The window a click on the app brings forward, or -1 to launch it instead.
// The mode is the app's X-Omarchy-Dock-Click: "new" launches, since each
// window is wanted fresh, and "workspace" brings back a window only from the
// workspace in front of the user, since one elsewhere was opened for other
// work. Either way a minimized window comes back first, since the dock is
// the only way back to it. Any other mode picks among all the app's windows.
function pickClickWindow(mode, windows, workspaceId) {
  var list = windows || []
  if (mode !== "new" && mode !== "workspace") return pickWindow(list, workspaceId)

  var candidates = []
  for (var i = 0; i < list.length; i++) {
    if (list[i].minimized || (mode === "workspace" && list[i].workspaceId === workspaceId)) candidates.push(i)
  }
  var picked = pickWindow(candidates.map(function(index) { return list[index] }), workspaceId)
  return picked < 0 ? -1 : candidates[picked]
}

// Logical units before Omarchy's display scaling.
var appearanceRanges = {
  iconSize: [24, 64, 28],
  iconSpacing: [0, 24, 10],
  hoverZoom: [0, 60, 38],
  padding: [2, 24, 2],
  edgeGap: [0, 24, 1],
  radius: [0, 36, 20],
  borderWidth: [0, 4, 1],
  transparency: [0, 100, 20]
}

var defaultTransparencyMode = "theme"
var appearanceKeys = Object.keys(appearanceRanges).concat(["transparencyMode"])

var workspaceModes = ["floating", "dwindle", "scrolling"]

function selectedWorkspaceModes(value) {
  if (!Array.isArray(value)) return workspaceModes.slice()
  return workspaceModes.filter(function(mode) { return value.indexOf(mode) >= 0 })
}

var clickShortcutKeys = ["newInstanceShortcut", "minimizeShortcut", "closeWindowShortcut"]

function clickShortcut(value) {
  return ["ctrl", "shift", "alt"].includes(value) ? value : "off"
}

function clickShortcuts(entry) {
  var result = {}
  var assigned = []
  clickShortcutKeys.forEach(function(key) {
    var modifier = clickShortcut(entry[key])
    result[key] = assigned.includes(modifier) ? "off" : modifier
    if (result[key] !== "off") assigned.push(modifier)
  })
  return result
}

function setClickShortcut(settings, key, value) {
  var shortcuts = clickShortcuts(settings)
  if (!clickShortcutKeys.includes(key)) return shortcuts
  var modifier = clickShortcut(value)
  var currentOwner = clickShortcutKeys.find(function(other) { return other !== key && shortcuts[other] === modifier })
  if (modifier !== "off" && currentOwner) shortcuts[currentOwner] = shortcuts[key]
  shortcuts[key] = modifier
  return shortcuts
}

function pickWindowForAction(windows, workspaceId) {
  var first = -1
  for (var i = 0; i < windows.length; i++) {
    var window = windows[i]
    if (window.workspaceId !== workspaceId || window.minimized || window.hidden || !window.address) continue
    if (window.activated) return i
    if (first < 0) first = i
  }
  return first
}

function dockSettings(config, legacyAutohide) {
  var entry = config || {}
  var visibility = ["fixed", "autohide", "dynamic"].indexOf(entry.visibility) >= 0
    ? entry.visibility : legacyAutohide ? "autohide" : "fixed"
  var settings = Object.assign(clickShortcuts(entry), {
    visibility: visibility,
    appScope: entry.appScope === "current" ? "current" : "all",
    hoverWindowList: entry.hoverWindowList !== false,
    hoverCloseButton: entry.hoverCloseButton !== false,
    hoverForceButton: entry.hoverForceButton === true,
    transparencyMode: entry.transparencyMode === "manual" ? "manual" : defaultTransparencyMode,
    workspaceModes: selectedWorkspaceModes(entry.workspaceModes)
  })
  for (var key in appearanceRanges) {
    var range = appearanceRanges[key]
    var value = typeof entry[key] === "number" && isFinite(entry[key]) ? entry[key] : range[2]
    settings[key] = Math.min(range[1], Math.max(range[0], Math.round(value)))
  }
  return settings
}

function glassOpacity(settings, themeOpacity, originalOpacity) {
  if (settings.transparencyMode === "theme") return themeOpacity

  var opacity = 1 - settings.transparency / 100
  // Preserve the original three stops at 20% transparency. Their spread
  // shrinks towards the ends so 0% and 100% have a uniform alpha.
  var spread = Math.min(opacity / 0.8, (1 - opacity) / 0.2)
  return opacity + (originalOpacity - 0.8) * spread
}

function touchesDock(client, bounds) {
  if (!client || client.mapped === false || client.hidden === true || !client.at || !client.size)
    return false
  var x = client.at[0]
  var y = client.at[1]
  return x < bounds.x + bounds.width && x + client.size[0] > bounds.x
    && y < bounds.y + bounds.height && y + client.size[1] > bounds.y
}

// Keep ordinary floating windows outside the reserved strip. Move and,
// only for a window bigger than the usable span, shrink along one axis.
function fitFloatingWindow(client, side, near, far) {
  if (!client || client.mapped === false || client.hidden === true || !client.floating
      || client.fullscreen || !client.at || !client.size || !(far > near)) return null
  var axis = isVertical(side) ? 0 : 1
  var start = client.at[axis]
  var size = client.size[axis]
  if (!Number.isFinite(start) || !(size > 0) || !Number.isFinite(size)
      || !Number.isFinite(client.size[1 - axis])) return null
  var firstEdge = side === "left" || side === "top"
  if (firstEdge ? start >= near : start + size <= far) return null
  var length = Math.min(size, far - near)
  var target = firstEdge ? near : far - length
  return { axis: axis, delta: target - start, length: length }
}

function savedWorkspaceMode(text, field) {
  var pattern = field === "default" ? /\bdefault\s*=\s*"(dwindle|scrolling|floating)"/
    : /\bmode\s*=\s*"(dwindle|scrolling|floating)"/
  var match = pattern.exec(text || "")
  return match ? match[1] : ""
}

if (typeof module !== "undefined") {
  module.exports = {
    appearanceRanges: appearanceRanges,
    appearanceKeys: appearanceKeys,
    defaultTransparencyMode: defaultTransparencyMode,
    glassOpacity: glassOpacity,
    dockSettings: dockSettings,
    setClickShortcut: setClickShortcut,
    clickShortcutKeys: clickShortcutKeys,
    pickWindowForAction: pickWindowForAction,
    touchesDock: touchesDock,
    windowAppIds: windowAppIds,
    pinnedWindowApps: pinnedWindowApps,
    canRememberWindow: canRememberWindow,
    windowPinExecutable: windowPinExecutable,
    unregisteredKey: unregisteredKey,
    safeIconName: safeIconName,
    iconLookupHints: iconLookupHints,
    iconNameKey: iconNameKey,
    domainHints: domainHints,
    fitFloatingWindow: fitFloatingWindow,
    savedWorkspaceMode: savedWorkspaceMode,
    selectedWorkspaceModes: selectedWorkspaceModes,
    normalizePosition: normalizePosition,
    isVertical: isVertical,
    normalizeId: normalizeId,
    pinnedIds: pinnedIds,
    isDockWindow: isDockWindow,
    isMinimizedWorkspace: isMinimizedWorkspace,
    claimingEntryId: claimingEntryId,
    standInKey: standInKey,
    buildItems: buildItems,
    minimizedFromWorkspace: minimizedFromWorkspace,
    itemsInWorkspace: itemsInWorkspace,
    globalInsertionIndex: globalInsertionIndex,
    orderItems: orderItems,
    orderWithKeyAt: orderWithKeyAt,
    dropIndex: dropIndex,
    pinsInOrder: pinsInOrder,
    pickWindow: pickWindow,
    pickClickWindow: pickClickWindow
  }
}
