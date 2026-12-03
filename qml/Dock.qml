import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.services as Services
import "DockModel.js" as DockModel

// A layer-shell dock for selected workspace layouts.
Item {
  id: root

  readonly property string pluginId: "elmegga.omadock"
  property var shell: null
  property var pluginEntry: ({})
  property string settingsError: ""
  property bool configReadable: false

  property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
  property var dockConfig: ({})
  property var defaultDockConfig: ({})

  // Standalone library for the service. External services receive a scoped
  // shell API, while dock preferences stay in the native CLI's config.
  Services.AppLibrary { id: library; omarchyPath: root.omarchyPath }

  function parseDockConfig(source) {
    try {
      var dock = JSON.parse(source).dock
      return Util.isPlainObject(dock) ? dock : ({})
    } catch (error) {
      return null
    }
  }

  FileView {
    path: root.configHome + "/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      try {
        var config = JSON.parse(text())
        if (!Util.isPlainObject(config) || config.version !== 1) {
          root.configReadable = false
          return
        }
        var dock = Util.isPlainObject(config.dock) ? config.dock : ({})
        var entries = Array.isArray(config.plugins) ? config.plugins : []
        var entry = entries.find(function(candidate) { return candidate && candidate.id === root.pluginId }) || ({})
        if (JSON.stringify(dock) !== JSON.stringify(root.dockConfig)) root.dockConfig = dock
        if (JSON.stringify(entry) !== JSON.stringify(root.pluginEntry)) root.pluginEntry = entry
        root.configReadable = true
      } catch (error) {
        root.configReadable = false
        root.settingsError = "saveError"
      }
    }
    onLoadFailed: {
      root.configReadable = false
      root.dockConfig = ({})
      root.pluginEntry = ({})
    }
    onFileChanged: reload()
  }

  FileView {
    path: root.omarchyPath + "/config/omarchy/shell.json"
    printErrors: false
    onLoaded: root.defaultDockConfig = root.parseDockConfig(text()) || ({})
  }
  readonly property string position: DockModel.normalizePosition(dockConfig.position)
  readonly property bool vertical: DockModel.isVertical(position)
  readonly property var settings: DockModel.dockSettings(pluginEntry, dockConfig.autohide === true)
  readonly property var appearanceRanges: DockModel.appearanceRanges
  readonly property string defaultTransparencyMode: DockModel.defaultTransparencyMode
  readonly property bool appearanceCustomized: settings.transparencyMode !== defaultTransparencyMode || Object.keys(appearanceRanges).some(function(key) {
    return root.settings[key] !== root.appearanceRanges[key][2]
  })

  function saveSetting(key, value) {
    var proposed = Object.assign({}, pluginEntry)
    proposed[key] = value
    var normalized = DockModel.dockSettings(proposed, dockConfig.autohide === true)
    if (!Object.prototype.hasOwnProperty.call(normalized, key)) return
    proposed[key] = normalized[key]
    persistSettings(proposed)
  }

  function resetAppearance(key) {
    if (key !== undefined && DockModel.appearanceKeys.indexOf(key) < 0) return
    var proposed = Object.assign({}, pluginEntry)
    var keys = key === undefined ? DockModel.appearanceKeys : [key]
    for (var i = 0; i < keys.length; i++) delete proposed[keys[i]]
    persistSettings(proposed)
  }

  function persistSettings(proposed) {
    delete proposed.tinted
    if (JSON.stringify(pluginEntry) === JSON.stringify(proposed)) return
    if (!configReadable || !shell || !shell.updateEntryInline(pluginId, proposed)) {
      root.settingsError = "saveError"
      return
    }
    root.pluginEntry = Object.assign({ id: pluginId }, proposed)
    root.settingsError = ""
  }
  function setClickShortcut(key, value) {
    var shortcuts = DockModel.setClickShortcut(root.settings, key, value)
    root.persistSettings(Object.assign({}, root.pluginEntry, shortcuts))
  }

  function toggleWorkspaceMode(mode) {
    var selected = settings.workspaceModes.slice()
    var index = selected.indexOf(mode)
    if (index < 0) selected.push(mode)
    else selected.splice(index, 1)
    saveSetting("workspaceModes", selected)
  }

  readonly property bool appsOpen: appGrid.opened
  readonly property var windowPins: DockModel.pinnedWindowApps(pluginEntry.windowPins)
  property var pendingWindowPin: null

  Process {
    id: executableProbe

    stdout: StdioCollector {
      id: executableOutput
    }
    onExited: function(exitCode, exitStatus) {
      var request = root.pendingWindowPin
      root.pendingWindowPin = null
      if (!request) return
      if (exitCode === 0) request.pin.executable = DockModel.windowPinExecutable(executableOutput.text.trim())
      root.saveWindowPin(request.key, request.pin)
    }
  }

  function saveWindowPin(key, pin) {
    var pins = Object.assign(Object.create(null), root.windowPins)
    if (pin) pins[key] = pin
    else delete pins[key]
    var proposed = Object.assign({}, root.pluginEntry, { windowPins: pins })
    root.persistSettings(proposed)
  }

  function pinItem(item, pinned) {
    if (!item) return
    if (root.entryFor(item)) {
      root.setPinned(item.key, pinned)
      return
    }
    if (!pinned) {
      root.saveWindowPin(item.key, null)
      return
    }
    if (!DockModel.canRememberWindow(item.key) || !item.windows.length || root.pendingWindowPin) return
    var window = item.windows[0]
    var ipc = window.client.lastIpcObject || ({})
    var pin = { name: root.nameFor(item), appIds: window.appIds.slice(), executable: "" }
    var pid = Number(ipc.pid)
    if (!Number.isSafeInteger(pid) || pid <= 1) {
      root.saveWindowPin(item.key, pin)
      return
    }
    root.pendingWindowPin = { key: item.key, pin: pin }
    executableProbe.command = ["readlink", "--", "/proc/" + pid + "/exe"]
    executableProbe.running = true
  }

  function canPin(item) {
    return !!item && (!!root.entryFor(item) || item.pinned || (DockModel.canRememberWindow(item.key) && item.windows.length > 0))
  }

  function canLaunch(item) {
    return !!item && (!!root.entryFor(item) || !!(root.windowPins[item.key] && root.windowPins[item.key].executable))
  }

  // The dock's order for the session, as desktop ids, set when the user moves
  // an app: a drag moves it, and keeping it in the dock puts it at the end. An
  // app the order does not know yet goes at the end. Pins are saved in this
  // order.
  property var order: []

  // A reorder shows at once rather than when the saved config comes back.
  property var pendingPins: null
  onDockConfigChanged: pendingPins = null

  // Entries that can claim a terminal app's window: those run in a terminal,
  // and those that hand the terminal an app id of their own.
  readonly property var terminalEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      var entry = values[i]
      if (entry.runInTerminal || String(entry.execString || "").indexOf("--app-id=") >= 0)
        out.push({ id: entry.id, execString: entry.execString, command: entry.command, runInTerminal: entry.runInTerminal })
    }
    return out
  }

  function entryForAppId(appId) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
    var id = DockModel.claimingEntryId(appId, root.terminalEntries)
    return id ? DesktopEntries.byId(id) : null
  }

  function entryForAppIds(ids) {
    for (var i = 0; i < ids.length; i++) {
      var entry = root.entryForAppId(ids[i])
      if (entry) return entry
    }
    return null
  }

  // A pinned app that is not installed has nothing to launch, so it is left
  // out until it is. Windows are matched to the desktop entry that claims them.
  readonly property var items: {
    var appsRevision = DesktopEntries.applications.values.length
    var pinned = (root.pendingPins || DockModel.pinnedIds(dockConfig, defaultDockConfig)).filter(function(id) {
      return !!DesktopEntries.byId(id)
    })

    var windows = []
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var client = toplevels[i]
      var toplevel = client.wayland
      if (toplevel && toplevel.parent) continue

      var ipc = client.lastIpcObject || ({})
      var ids = DockModel.windowAppIds(toplevel ? toplevel.appId : "", ipc)
      var appId = ids[0] || ""
      var key = DockModel.unregisteredKey(appId, client.address, ipc.initialTitle || client.title)
      var entry = root.windowPins[key] ? null : root.entryForAppIds(ids)
      var workspace = client.workspace || ipc.workspace
      windows.push({
        key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned)
          : key,
        hasEntry: !!entry,
        mapped: ipc.mapped,
        hidden: ipc.hidden === true,
        workspaceId: workspace ? workspace.id : -1,
        minimized: !!workspace && DockModel.isMinimizedWorkspace(workspace.name),
        minimizedFrom: DockModel.minimizedFromWorkspace(ipc.tags),
        stickyMonitor: ipc.pinned && client.monitor ? client.monitor.name : "",
        address: client.address,
        appId: appId,
        appIds: ids,
        client: client,
        toplevel: toplevel
      })
    }

    return DockModel.orderItems(DockModel.buildItems(pinned.concat(Object.keys(root.windowPins)), windows), root.order)
  }

  readonly property var itemsByKey: {
    var byKey = Object.create(null)
    for (var i = 0; i < root.items.length; i++) byKey[root.items[i].key] = root.items[i]
    return byKey
  }

  function itemFor(key) {
    return root.itemsByKey[key] || null
  }

  onItemsChanged: settleLaunches()

  function shownKeys() {
    return root.items.map(function(item) { return item.key })
  }

  // An app launched from the dock pulses its dot until a new window of it
  // shows up, or for ten seconds if none does.
  property var launches: Object.create(null)
  readonly property int launchTimeout: 10000

  function isLaunching(key) {
    return root.launches[key] !== undefined
  }

  function settleLaunches() {
    var next = Object.create(null)
    var changed = false
    var now = Date.now()
    for (var key in root.launches) {
      var launch = root.launches[key]
      var item = root.itemsByKey[key]
      var windows = item ? item.windows.length : 0
      if (windows > launch.windows || now - launch.at > root.launchTimeout) changed = true
      else next[key] = launch
    }
    if (changed) root.launches = next
  }

  Timer {
    interval: 1000
    repeat: true
    running: Object.keys(root.launches).length > 0
    onTriggered: root.settleLaunches()
  }

  function entryFor(item) {
    return item ? DesktopEntries.byId(item.key) : null
  }

  readonly property var desktopIconHints: {
    var names = Object.create(null)
    var domains = Object.create(null)
    var desktopEntries = DesktopEntries.applications.values

    function indexIcon(lookup, key, icon) {
      if (!key) return
      // An ambiguous label should fall back to the icon theme's own name.
      if (!(key in lookup)) lookup[key] = icon
      else if (lookup[key] !== icon) lookup[key] = ""
    }

    for (var i = 0; i < desktopEntries.length; i++) {
      var app = desktopEntries[i]
      if (!app.icon || app.noDisplay) continue
      indexIcon(names, DockModel.iconNameKey(app.name), app.icon)
      DockModel.domainHints(app.execString, false).forEach(function(host) {
        indexIcon(domains, host, app.icon)
      })
    }
    return { names: names, domains: domains }
  }

  function iconFor(item) {
    var entry = entryFor(item)
    var window = item && item.windows[0]
    var ipc = window ? window.client.lastIpcObject : null
    var pin = item ? root.windowPins[item.key] : null
    var titles = entry ? [entry.name] : (window ? [ipc ? ipc.initialTitle : "", window.client.title] : [])
    if (pin && pin.name) titles.push(pin.name)
    var ids = window ? window.appIds : (pin ? pin.appIds : [])
    var hints = DockModel.iconLookupHints(ids, titles, entry ? entry.execString : "")
    var candidates = entry ? [entry.icon, entry.id] : []
    candidates = candidates.concat(hints.exact)
    for (var i = 0; i < hints.domains.length; i++) {
      var domainIcon = desktopIconHints.domains[hints.domains[i]]
      if (domainIcon) candidates.push(domainIcon)
    }
    for (var j = 0; j < hints.names.length; j++) {
      var titleIcon = desktopIconHints.names[DockModel.iconNameKey(hints.names[j])]
      if (titleIcon) candidates.push(titleIcon)
    }
    return library.iconSource(candidates.concat(hints.inferred))
  }

  function nameFor(item) {
    var entry = entryFor(item)
    if (entry) return library.entryName(entry)
    var window = item && item.windows[0]
    if (!window) return item && root.windowPins[item.key] ? root.windowPins[item.key].name : ""
    var ipc = window.client.lastIpcObject || ({})
    return String(ipc.initialTitle || window.client.title || window.appId || "").slice(0, 180)
  }

  function isWindowActive(window) {
    return window.client === Hyprland.activeToplevel || window.client.activated
      || (!!window.toplevel && window.toplevel.activated)
  }

  function launch(item) {
    if (!root.canLaunch(item)) return
    var entry = entryFor(item)
    var next = Object.assign(Object.create(null), root.launches)
    var fullItem = root.itemFor(item.key) || item
    next[item.key] = { at: Date.now(), windows: fullItem.windows.length }
    root.launches = next
    if (entry) root.launchEntry(entry)
    else Util.execArgv(["uwsm-app", "--", root.windowPins[item.key].executable])
  }

  function launchEntry(entry) {
    if (entry) library.launch(entry.id, entry.name)
  }

  readonly property bool modifiedClicksEnabled: DockModel.clickShortcutKeys.some(function(key) {
    return root.settings[key] !== "off"
  })
  readonly property string clickOwner: String(Date.now()) + "-" + Math.floor(Math.random() * 1000000)
  property bool modifiedClicksReady: false
  property bool configuringClicks: false
  property bool clickUpdatePending: false
  property bool clickRegistrationStarted: false
  property var modifiedPresses: []

  FileView {
    id: clickScript
    path: Qt.resolvedUrl("ModifiedClicks.lua")
    blockAllReads: true
    printErrors: false
  }

  function clickBridgeCommand(enabled) {
    var script = clickScript.text()
    if (!script) return []
    return ["hyprctl", "eval", "(function(...)\n" + script + "\nend)(" + JSON.stringify(clickOwner)
      + ", " + (enabled ? "true" : "false") + ")"]
  }

  function refreshClickBridge() {
    if (clickBridgeProcess.running) {
      root.clickUpdatePending = true
      return
    }
    if (!root.modifiedClicksEnabled && !root.clickRegistrationStarted) return
    root.configuringClicks = root.modifiedClicksEnabled
    root.modifiedClicksReady = false
    root.modifiedPresses = []
    var command = clickBridgeCommand(root.configuringClicks)
    if (!command.length) return
    root.clickRegistrationStarted = true
    clickBridgeProcess.command = command
    clickBridgeProcess.running = true
  }

  onModifiedClicksEnabledChanged: Qt.callLater(root.refreshClickBridge)

  Process {
    id: clickBridgeProcess

    onExited: function(code, status) {
      if (root.configuringClicks && code !== 0) console.warn("OmaDock modified-click bridge unavailable (" + code + ")")
      if (root.clickUpdatePending) {
        root.clickUpdatePending = false
        Qt.callLater(root.refreshClickBridge)
      }
    }
  }

  function recordModifiedPress(data) {
    if (!root.modifiedClicksEnabled) return
    if (data === "omadock-ready:" + clickOwner) {
      root.modifiedClicksReady = true
      console.log("OmaDock modified-click bridge ready")
      return
    }
    var match = /^omadock-click:([0-9-]+):(CTRL|SHIFT|ALT):(-?[0-9]+(?:\.[0-9]+)?):(-?[0-9]+(?:\.[0-9]+)?)$/.exec(data)
    if (!match || match[1] !== clickOwner) return
    root.modifiedPresses = root.modifiedPresses.slice(-7).concat([{
      modifier: ({ CTRL: Qt.ControlModifier, SHIFT: Qt.ShiftModifier, ALT: Qt.AltModifier })[match[2]],
      x: Number(match[3]),
      y: Number(match[4]),
      at: Date.now()
    }])
  }

  function useModifiedPress(press) {
    for (var i = root.modifiedPresses.length - 1; i >= 0; i--) {
      var sample = root.modifiedPresses[i]
      if (Math.abs(sample.at - press.at) > 110 || Math.hypot(sample.x - press.x, sample.y - press.y) > 14) continue
      root.modifiedPresses = root.modifiedPresses.slice(0, i).concat(root.modifiedPresses.slice(i + 1))
      return sample.modifier
    }
    return Qt.NoModifier
  }

  function clickApp(item, modifiers, workspaceId) {
    var modifier = modifiers === Qt.ControlModifier ? "ctrl"
      : modifiers === Qt.ShiftModifier ? "shift"
      : modifiers === Qt.AltModifier ? "alt" : ""
    if (modifier && modifier === root.settings.newInstanceShortcut) {
      root.launch(item)
    } else if (modifier && modifier === root.settings.minimizeShortcut) {
      root.minimize(item, workspaceId)
    } else if (modifier && modifier === root.settings.closeWindowShortcut) {
      root.closeWindow(root.windowForClickAction(item, workspaceId))
    } else {
      root.activate(item, workspaceId)
    }
  }

  function windowForClickAction(item, workspaceId) {
    if (!item || !(workspaceId >= 1)) return null
    var choices = item.windows.map(function(window) {
      return {
        workspaceId: window.workspaceId,
        minimized: window.minimized,
        hidden: window.hidden,
        address: root.windowAddress(window),
        activated: root.isWindowActive(window)
      }
    })
    var index = DockModel.pickWindowForAction(choices, workspaceId)
    return index < 0 ? null : item.windows[index]
  }

  function minimize(item, workspaceId) {
    var window = root.windowForClickAction(item, workspaceId)
    if (!window) return
    // Omarchy stores the original workspace and moves this window to its
    // minimized workspace. This is independent of the workspace's layout.
    Util.execArgv(["omarchy-hyprland-window-minimize", root.windowAddress(window)])
  }

  function activate(item, workspaceId) {
    if (!item) return
    var mode = library.dockClickMode(item.key)
    var index = DockModel.pickClickWindow(mode, item.windows.map(function(window) {
      return { workspaceId: window.workspaceId, minimized: window.minimized, activated: root.isWindowActive(window) }
    }), workspaceId)
    if (index < 0) {
      root.launch(item)
      return
    }
    root.bringForward(item.windows[index], workspaceId)
  }

  property var pendingNoAnimUnsets: []

  function scheduleNoAnimUnset(address) {
    if (pendingNoAnimUnsets.indexOf(address) < 0)
      pendingNoAnimUnsets = pendingNoAnimUnsets.concat([address])
    noAnimUnsetTimer.restart()
  }

  function flushNoAnimUnsets() {
    noAnimUnsetTimer.stop()
    var addresses = pendingNoAnimUnsets
    pendingNoAnimUnsets = []
    for (var i = 0; i < addresses.length; i++)
      Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"unset\", window = \"address:" + addresses[i] + "\" })")
  }

  // If the dock is disabled or reloaded within 400ms of restoring a minimized
  // window, flush pending resets immediately so no_anim isn't left stuck on.
  Component.onDestruction: {
    flushNoAnimUnsets()
    if (root.clickRegistrationStarted) {
      var command = root.clickBridgeCommand(false)
      if (command.length) Quickshell.execDetached(command)
    }
  }

  Timer {
    id: noAnimUnsetTimer
    interval: 400
    repeat: false
    onTriggered: root.flushNoAnimUnsets()
  }

  function windowAddress(window) {
    var value = String(window.address || "").trim().replace(/^0x/i, "")
    return /^[0-9a-f]+$/i.test(value) ? "0x" + value : ""
  }

  function addressTarget(window) {
    var address = root.windowAddress(window)
    return address ? 'window = "address:' + address + '"' : ""
  }

  // A window the dock brings forward lands on top of the others, focused; a
  // minimized one first comes back to the workspace in front of the user.
  function bringForward(window, workspaceId) {
    var target = root.addressTarget(window)
    if (!target) {
      if (window.toplevel) window.toplevel.activate()
      return
    }
    if (window.minimized) {
      if (!(workspaceId >= 1)) return
      // A restored window is simply there again, without animating in.
      Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"1\", " + target + " })")
      Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + workspaceId + "\", " + target + " })")
      scheduleNoAnimUnset(root.windowAddress(window))
    }
    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = \"top\", " + target + " })")
  }

  function windowTitle(window) {
    if (!window) return ""
    return String((window.client && window.client.title) || (window.toplevel && window.toplevel.title) || window.appId || "").slice(0, 240)
  }

  function forceCloseWindow(window) {
    if (!window || !settings.hoverForceButton) return
    var target = root.addressTarget(window)
    if (target) Hyprland.dispatch("hl.dsp.window.kill({ " + target + " })")
  }

  function closeWindow(window) {
    if (!window) return
    if (window.toplevel) {
      window.toplevel.close()
      return
    }
    var target = root.addressTarget(window)
    if (target) Hyprland.dispatch("hl.dsp.window.close({ " + target + " })")
  }

  function quit(item) {
    if (item) item.windows.slice().forEach(root.closeWindow)
  }

  function openApps() {
    appGrid.open()
  }

  readonly property var pinnedKeys: root.pendingPins || DockModel.pinnedIds(root.dockConfig, root.defaultDockConfig)

  function isPinned(key) {
    return root.pinnedKeys.indexOf(key) >= 0
  }

  // Moves an app to a slot in the dock's order, pinning it there; the pins are
  // saved in the new order. The index counts the slots once the app has left
  // its own.
  function placeAt(key, index, visibleKeys) {
    if (!key) return
    var order = root.shownKeys()
    root.order = DockModel.orderWithKeyAt(order, key, DockModel.globalInsertionIndex(order, key, index, visibleKeys))
    if (!DesktopEntries.byId(key)) return
    var pinned = Object.create(null)
    root.pinnedKeys.forEach(function(other) { pinned[other] = true })
    pinned[key] = true
    root.savePins(DockModel.pinsInOrder(root.order, pinned, root.pinnedKeys))
  }

  // A reorder shows at once; the saved config catches up after.
  function savePins(pins) {
    root.pendingPins = pins
    Util.execArgv(["omarchy-dock", "pinned"].concat(pins))
  }

  function moveItem(fromIndex, toIndex, visibleKeys) {
    if (fromIndex !== toIndex) root.placeAt(visibleKeys[fromIndex], toIndex, visibleKeys)
  }

  // An app dropped before the slot at index, counted as the slots stand.
  function pinAt(key, index, visibleKeys) {
    var from = visibleKeys.indexOf(key)
    root.placeAt(key, from >= 0 && from < index ? index - 1 : index, visibleKeys)
  }

  // Keeping an app in the dock puts it at the end; taking one out leaves it in
  // its slot while it still runs.
  function setPinned(key, pinned) {
    if (!key) return
    if (pinned) {
      root.placeAt(key, root.shownKeys().length)
    } else {
      root.pendingPins = root.pinnedKeys.filter(function(other) { return other !== key })
      Util.execArgv(["omarchy-dock", "unpin", key])
    }
  }

  // Omarchy implements floating outside Hyprland's tiledLayout field.
  // Watch its workspace state directly, including changes made with Super+L.
  readonly property string modeDirectory: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/workspace-layouts"
  readonly property string defaultWorkspaceMode: DockModel.savedWorkspaceMode(defaultModeFile.text, "default")

  WatchedFile {
    id: defaultModeFile
    path: root.modeDirectory + "/default.lua"
  }

  function refresh() {
    defaultModeFile.reread()
    var windows = docks.instances
    for (var i = 0; i < windows.length; i++) windows[i].rereadWorkspaceMode()
  }

  Component.onCompleted: {
    settleLaunches()
    var unregistered = root.items.filter(function(item) { return !root.entryFor(item) }).length
    Qt.callLater(root.refreshClickBridge)
    console.log("OmaDock 0.3.11 service loaded; " + unregistered + " running app groups without a launcher")
  }

  readonly property bool trackWindows: settings.visibility !== "autohide" && docks.instances.some(function(panel) {
    return panel.shown
  })

  Timer {
    interval: 350
    repeat: true
    running: root.trackWindows
    triggeredOnStart: true
    onTriggered: {
      if (root.settings.visibility === "fixed") {
        var panels = docks.instances
        for (var i = 0; i < panels.length; i++) panels[i].respectReservedStrip()
      }
      Hyprland.refreshToplevels()
    }
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (name === "custom") root.recordModifiedPress(event.data)
      else if (name === "configreloaded") {
        root.refresh()
        root.refreshClickBridge()
      }
      // Hyprland's window and workspace lists do not follow fullscreen on
      // their own.
      else if (name === "fullscreen") {
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()
      }
    }
  }

  ShellIpc {
    target: "omarchy.dock"

    // The layout commands call this after changing a workspace's mode.
    function refresh(): void { root.refresh() }
    function apps(): void { appGrid.toggle() }
    function settings(): void {
      var panels = docks.instances
      for (var i = 0; i < panels.length; i++) {
        if (panels[i].monitor === Hyprland.focusedMonitor && panels[i].workspaceId >= 1) {
          panels[i].showSettings()
          return
        }
      }
    }
  }

  // An app dragged out of the app grid: the grid holds the pointer and
  // reports where it is, and the dock on that screen shows where it would land.
  function dockOn(screen) {
    var windows = docks.instances
    for (var i = 0; i < windows.length; i++) {
      if (windows[i].screen === screen) return windows[i]
    }
    return null
  }

  function moveExternalDrag(screen, x, y) {
    var windows = docks.instances
    for (var i = 0; i < windows.length; i++) {
      if (windows[i].screen === screen) windows[i].moveExternalDrag(x, y)
      else windows[i].endExternalDrag()
    }
  }

  function dropExternalDrag(screen, x, y, key) {
    var target = root.dockOn(screen)
    if (target) target.dropExternalDrag(x, y, key)
    root.endExternalDrag()
  }

  function endExternalDrag() {
    var windows = docks.instances
    for (var i = 0; i < windows.length; i++) windows[i].endExternalDrag()
  }

  Variants {
    id: docks
    model: Quickshell.screens

    delegate: Component {
      DockWindow {
        required property var modelData

        screen: modelData
        dock: root
      }
    }
  }

  AppGrid {
    id: appGrid
    appLibrary: library
    dock: root
  }
}
