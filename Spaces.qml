import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Workspace switcher that shows which apps are open on each workspace.
//
// Each workspace is a pill. The active pill (and, depending on settings, the
// hovered or every occupied pill) slides open to reveal the app icons of its
// windows. Left-click a pill to focus the workspace, left-click an icon to
// focus that window, scroll to step through workspaces, right-click for
// settings. Settings persist inline on this widget's shell.json entry.
Panel {
  id: root
  // True while Super is held (set over IPC by the Super key bindings).
  property bool superHeld: false
  // Numbers only show if the user turned the setting on, so the bindings
  // do nothing for anyone who has not opted in.
  readonly property bool numbersVisible: superHeld && cfg.holdSuperNumbers
  moduleName: "tornikegomareli.spaces"
  ipcTarget: "tornikegomareli.spaces"
  manageIpc: false

  // ------------------------------------------------------------ settings

  readonly property var cfg: Model.resolveSettings(root.settings)

  function applySetting(delta) {
    var entry = Model.mergedEntry(root.moduleName, root.settings, delta)
    // Applied locally first so the widget redraws on the click itself; the
    // shell.json write comes back through the bar as the same value.
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function resetSettings() {
    var entry = { id: root.moduleName }
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  // ------------------------------------------------------------ geometry & colors

  readonly property bool vertical: bar ? bar.vertical : false
  readonly property int barSize: bar ? bar.barSize : Style.bar.sizeHorizontal
  readonly property color fg: bar ? bar.barForeground : Commons.Color.foreground
  readonly property color bg: bar ? bar.background : Commons.Color.background
  // Popup cards sit on the shell's opaque popup surface, not on the bar. With a
  // transparent bar `barForeground` is sampled from the wallpaper and can be as
  // dark as that surface, which left panel and preview text unreadable.
  readonly property color fgPopup: Commons.Color.popups.text
  readonly property color bgPopup: Commons.Color.popups.background
  // White agent marks swap to their dark twin on a light bar.
  readonly property bool lightBar: 0.2126 * bg.r + 0.7152 * bg.g + 0.0722 * bg.b >= 0.5
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property int pillThickness: Model.pillThickness(barSize, cfg.pillHeight, Style.space(Model.PILL_LIMITS.autoInset))
  readonly property int iconPx: Math.min(cfg.iconSize, pillThickness - Style.space(4))
  readonly property int pillRadius: Model.pillRadius(pillThickness, Style.cornerRadius > 0, cfg.pillShape)
  readonly property int dur: Model.durationFor(cfg, 280)
  readonly property int fastDur: Model.durationFor(cfg, 160)
  readonly property real trailingGap: vertical ? 0 : Style.spaceReal(1.5)
  readonly property var metrics: Model.densityMetrics(cfg.density)
  readonly property bool widgetHovered: widgetHover.hovered

  readonly property bool themeFills: cfg.pillColors === "theme"

  function activeFill() {
    if (cfg.activeStyle === "solid") return root.fg
    if (cfg.activeStyle === "accent") return Commons.Color.accent
    // Theme colours: the accent at the theme's selected-fill alpha.
    return root.themeFills ? Style.selectedAccentFill : Util.alpha(root.fg, 0.18)
  }

  function activeText() {
    return cfg.activeStyle === "subtle" ? root.fg : root.bg
  }

  // ------------------------------------------------------------ Hyprland state

  // Bumped after Hyprland reports window moves, so positions (and therefore
  // icon order) re-read the freshly refreshed IPC objects.
  property int revision: 0

  // Not Hyprland.monitorFor(): a monitor that is switched back on can reach
  // this bar before Quickshell has seen Hyprland add it, and monitorFor()
  // then answers null for good. Looking it up in the list re-runs whenever
  // a monitor comes or goes.
  readonly property var monitor: {
    var w = root.QsWindow.window
    var name = w && w.screen ? w.screen.name : ""
    var monitors = Hyprland.monitors.values
    for (var i = 0; name && i < monitors.length; i++)
      if (monitors[i].name === name) return monitors[i]
    return null
  }

  readonly property int currentWorkspaceId: {
    if (cfg.perMonitor && root.monitor && root.monitor.activeWorkspace) return root.monitor.activeWorkspace.id
    return Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
  }

  // Omarchy 4.5 assigns each monitor a block of ten global workspace IDs.
  // Only opt in when its state file identifies this monitor; older setups
  // and the all-monitor view keep their existing global numbering.
  // Omarchy 4.6 moved the file from monitor-workspaces to monitors/workspaces
  // (same format); read the new one and fall back to the 4.5 path.
  readonly property string omarchyStateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy"
  property var blocksText: null
  property var legacyBlocksText: null
  readonly property var workspaceBlocks: Model.parseWorkspaceBlocks(
    Model.workspaceBlocksText(root.blocksText, root.legacyBlocksText))
  readonly property int workspaceBlock: Model.monitorWorkspaceBlock(
    root.workspaceBlocks, root.monitor ? root.monitor.name : "", cfg.perMonitor, cfg.numbering)

  // Global numbering shows real ids, so the always-shown workspaces come
  // from this monitor's persistent workspace rules, or else the workspaces
  // already on it. Per-monitor numbering keeps the 1..N slots.
  readonly property string numbering: cfg.numbering
  onNumberingChanged: root.loadWorkspaceRules()
  property string rulesText: ""
  property string pendingRulesText: ""
  readonly property var ruleIds: Model.parseWorkspaceRules(root.rulesText, root.monitor ? root.monitor.name : "")
  readonly property var alwaysShowIds: {
    if (cfg.numbering !== "global") return undefined
    if (root.ruleIds.length) return root.ruleIds
    var ids = []
    var values = Hyprland.workspaces.values
    for (var i = 0; i < values.length; i++)
      if (values[i].monitor === root.monitor && values[i].id > 0) ids.push(values[i].id)
    return ids
  }

  // A request during a run queues one more for when it exits, like rescanIcons.
  property bool rulesReloadPending: false

  function loadWorkspaceRules() {
    if (cfg.numbering !== "global") return
    root.rulesReloadPending = workspaceRules.running
    if (!workspaceRules.running) workspaceRules.running = true
  }

  Process {
    id: workspaceRules
    command: ["hyprctl", "workspacerules", "-j"]
    stdout: SplitParser { onRead: function(line) { root.pendingRulesText += line + "\n" } }
    onStarted: root.pendingRulesText = ""
    onExited: {
      root.rulesText = root.pendingRulesText
      if (root.rulesReloadPending) Qt.callLater(root.loadWorkspaceRules)
    }
  }

  FileView {
    path: root.omarchyStateDir + "/monitors/workspaces"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoadFailed: root.blocksText = null
    onLoaded: root.blocksText = text()
  }

  FileView {
    path: root.omarchyStateDir + "/monitor-workspaces"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoadFailed: root.legacyBlocksText = null
    onLoaded: root.legacyBlocksText = text()
  }

  // Workspace focused before the current one, for "click active = go back".
  property int previousWorkspaceId: -1
  property int lastWorkspaceId: -1

  property var windowFocusHistory: []
  property string pendingWindowFocus: ""
  // Window of the last activewindowv2 event, to tell a retitle from a focus change.
  property string lastActiveEvent: ""

  function liveWindowAddresses() {
    // Spaces represents regular workspaces. An overlay must not become the
    // return target when switching the workspace underneath it.
    return Hyprland.toplevels.values.filter(function(toplevel) {
      return toplevel.workspace && toplevel.workspace.id > 0
    }).map(function(toplevel) {
      return Model.normalizeAddress(toplevel.address)
    })
  }

  function backgroundWindowAddress() {
    var active = Hyprland.activeToplevel
    if (!active) return ""
    if (active.workspace && active.workspace.id > 0) return Model.normalizeAddress(active.address)
    var monitor = Hyprland.focusedMonitor
    var workspace = monitor ? monitor.activeWorkspace : Hyprland.focusedWorkspace
    if (!workspace || workspace.id <= 0) return ""
    var addresses = workspace.toplevels.values.map(function(toplevel) {
      return Model.normalizeAddress(toplevel.address)
    })
    for (var i = 0; i < root.windowFocusHistory.length; i++) {
      var address = root.windowFocusHistory[i]
      if (addresses.indexOf(address) !== -1) return address
    }
    var last = Model.normalizeAddress((workspace.lastIpcObject || {}).lastwindow)
    return addresses.indexOf(last) !== -1 ? last : ""
  }

  function rememberFocusedWindow(address) {
    var current = Model.normalizeAddress(address === undefined ? root.backgroundWindowAddress() : address)
    var open = root.liveWindowAddresses()
    if (!current || open.indexOf(current) === -1) return
    if (root.pendingWindowFocus) {
      // Entering a workspace can focus its last window before the requested
      // one. Keep the origin as "previous" until the requested focus arrives.
      if (open.indexOf(root.pendingWindowFocus) !== -1 && current !== root.pendingWindowFocus) return
      root.pendingWindowFocus = ""
      windowFocusTimeout.stop()
    }
    root.windowFocusHistory = Model.rememberWindowFocus(
      root.windowFocusHistory, current, open)
  }

  Timer {
    id: windowFocusTimeout
    // Recovery only: a failed dispatch must not leave history paused. A
    // successful focus clears the request immediately, without a delay.
    interval: 1000
    onTriggered: {
      root.pendingWindowFocus = ""
      root.rememberFocusedWindow()
    }
  }

  onCurrentWorkspaceIdChanged: {
    if (root.lastWorkspaceId > 0 && root.lastWorkspaceId !== root.currentWorkspaceId)
      root.previousWorkspaceId = root.lastWorkspaceId
    root.lastWorkspaceId = root.currentWorkspaceId
    if (root.currentWorkspaceId === root.previewWorkspaceId && !root.cfg.previewActive) root.hidePreview()
  }

  // Addresses (normalized) of windows that requested attention and have not
  // been focused since.
  property var urgentAddresses: ({})

  function setUrgent(address, urgent) {
    var key = Model.normalizeAddress(address)
    if (key === "" || (!!root.urgentAddresses[key]) === urgent) return
    var next = ({})
    for (var k in root.urgentAddresses) if (k !== key) next[k] = true
    if (urgent) next[key] = true
    root.urgentAddresses = next
  }

  function isUrgent(address) {
    return root.cfg.urgentHighlight && !!root.urgentAddresses[Model.normalizeAddress(address)]
  }

  // ------------------------------------------------------------ agents

  // Coding agents report in through reporter hooks (for example,
  // hooks/claude-hook):
  //   { [session]: { state: "working" | "waiting" | "done" | "idle", pids: [...] } }
  // Reporters are trusted for their own lifecycle, but not forever: a crashed
  // reporter never sends "end", so live claims are rechecked against /proc.
  property var agents: ({})
  property var liveAgentPids: ({})
  property bool agentProbeSeen: false
  property bool agentProbeFailed: false

  readonly property var pidByAddress: {
    var map = ({})
    for (var id in root.workspaceMap) {
      var windows = root.workspaceMap[id].windows
      for (var i = 0; i < windows.length; i++) map[windows[i].address] = windows[i].pid
    }
    return map
  }

  readonly property var agentWindows: {
    var list = []
    for (var id in root.workspaceMap) {
      var windows = root.workspaceMap[id].windows
      for (var i = 0; i < windows.length; i++)
        list.push({ address: String(windows[i].address), pid: windows[i].pid })
    }
    return list
  }

  readonly property var agentByAddress: {
    if (!root.cfg.agentStatus) return ({})
    return Model.agentWindowStates(root.agents, root.agentWindows)
  }

  function agentStateFor(addresses) {
    var best = ""
    var rank = { waiting: 3, working: 2, done: 1 }
    for (var i = 0; i < addresses.length; i++) {
      var state = root.agentByAddress[addresses[i]] || ""
      if (state && (!best || rank[state] > rank[best])) best = state
    }
    return best
  }

  // PID of the window that owns an agent: its nearest ancestor window.
  function agentWindowPid(agent) {
    var windowPids = ({})
    for (var address in root.pidByAddress) windowPids[root.pidByAddress[address]] = true
    for (var i = 0; i < agent.pids.length; i++) if (windowPids[agent.pids[i]]) return agent.pids[i]
    return 0
  }

  function activeWindowAddress() {
    var active = Hyprland.activeToplevel
    return active ? String(active.address) : ""
  }

  function activeWindowPid() {
    return root.pidByAddress[root.activeWindowAddress()] || 0
  }

  // Whether the window showing an agent is the one in focus. A pinned address
  // is exact; without one, fall back to the shared window PID.
  function agentWindowMatchesActive(agent) {
    if (agent.address) return agent.address === root.activeWindowAddress()
    return root.agentWindowPid(agent) === root.activeWindowPid()
  }

  function applyAgent(session, state, pidsCsv) {
    var next = ({})
    for (var k in root.agents) if (k !== session) next[k] = root.agents[k]
    if (state === "end") {
      root.agents = next
      return
    }
    var reported = Model.normalizeAgentState(state)
    if (!reported) return
    var pids = Model.parsePids(pidsCsv)
    var prev = root.agents[session]
    // Keep the window this agent was pinned to while it still exists; a
    // single-instance terminal reports one PID for every window, so without a
    // pin the badge would spill onto its siblings.
    var address = (prev && prev.address) || ""
    if (address && root.pidByAddress[address] === undefined) address = ""
    if (!address) address = Model.agentPinAddress(pids, root.agentWindows, root.activeWindowAddress())
    var agent = { state: reported, pids: pids, address: address }
    // Finishing in the window you are looking at needs no check mark.
    if (reported === "done" && root.agentWindowMatchesActive(agent)) agent.state = "idle"
    next[session] = agent
    root.agents = next
  }

  // A crashed reporter leaves working/waiting behind with no "end". Recheck
  // the agent process itself: ancestors and terminals can outlive the agent.
  function startAgentProbe() {
    if (agentProbe.running) return
    var pids = Model.agentProcessIds(root.agents)
    if (!pids.length) return
    root.liveAgentPids = ({})
    root.agentProbeSeen = false
    root.agentProbeFailed = false
    agentProbe.command = ["bash", "-c", [
      'echo "spaces-agent-probe";',
      'if [[ ! -d /proc ]]; then echo "spaces-agent-probe-unavailable"; exit 0; fi;',
      'for pid in ' + pids.join(" ") + '; do',
      '[[ -r /proc/$pid/stat ]] || continue;',
      'stat=$(cat "/proc/$pid/stat" 2>/dev/null) || continue;',
      'rest=${stat##*) };',
      '[[ ${rest:0:1} != "Z" ]] && echo "$pid";',
      'done'
    ].join("\n")]
    agentProbe.running = true
  }

  function noteAgentProbe(line) {
    var text = String(line || "").trim()
    if (text === "spaces-agent-probe") {
      root.agentProbeSeen = true
      return
    }
    if (text === "spaces-agent-probe-unavailable") {
      root.agentProbeFailed = true
      return
    }
    var pid = Number(text)
    if (pid > 1) root.liveAgentPids[pid] = true
  }

  function finishAgentProbe() {
    var alive = root.liveAgentPids
    var seen = root.agentProbeSeen
    var failed = root.agentProbeFailed
    root.liveAgentPids = ({})
    root.agentProbeSeen = false
    root.agentProbeFailed = false
    // Never reap on a broken probe: an empty result must mean dead agents,
    // not a failed check.
    if (!seen || failed) return
    // pruneDeadAgents takes an array; liveAgentPids is a dedup map.
    root.agents = Model.pruneDeadAgents(root.agents, Object.keys(alive))
  }

  // Seeing a finished agent's window clears its check mark.
  function acknowledgeAgents() {
    if (!root.activeWindowAddress()) return
    var changed = false
    var next = ({})
    for (var k in root.agents) {
      var agent = root.agents[k]
      if (agent.state === "done" && root.agentWindowMatchesActive(agent)) {
        agent = { state: "idle", pids: agent.pids, address: agent.address }
        changed = true
      }
      next[k] = agent
    }
    if (changed) root.agents = next
  }

  Connections {
    target: Hyprland
    function onActiveToplevelChanged() {
      root.rememberFocusedWindow()
      Qt.callLater(root.acknowledgeAgents)
    }
  }

  Process {
    id: agentProbe
    stdout: SplitParser { onRead: function(line) { root.noteAgentProbe(line) } }
    onExited: root.finishAgentProbe()
  }

  Timer {
    id: agentProbeTimer
    interval: 60000
    repeat: true
    running: true
    onTriggered: root.startAgentProbe()
  }

  function appIdOf(toplevel) {
    if (toplevel.wayland && toplevel.wayland.appId) return toplevel.wayland.appId
    var ipc = toplevel.lastIpcObject
    return ipc && ipc["class"] ? ipc["class"] : ""
  }

  property var windowPlacements: ({})
  property var windowSnapshots: []

  // Every Hyprland.refreshToplevels() re-announces each window's address,
  // changed or not, so a binding that walked all windows re-ran once per
  // window per refresh. Each window watches only itself instead, and the
  // snapshot is built once per event-loop turn.
  Instantiator {
    model: Hyprland.toplevels
    delegate: QtObject {
      required property var modelData
      readonly property var watched: {
        var ws = modelData.workspace
        var wl = modelData.wayland
        return [modelData.address, modelData.title, modelData.lastIpcObject, ws, ws ? ws.id : -1,
          ws ? ws.name : "", ws ? ws.monitor : null, wl, wl ? wl.appId : "", wl ? wl.activated : false]
      }
      onWatchedChanged: Qt.callLater(root.updateWindowSnapshots)
    }
  }

  readonly property var windowSnapshotInputs: [root.revision, Hyprland.toplevels.values,
    Hyprland.activeToplevel, root.cfg.agentIcons]
  onWindowSnapshotInputsChanged: Qt.callLater(root.updateWindowSnapshots)

  function updateWindowSnapshots() {
    var toplevels = Hyprland.toplevels.values
    var activeToplevel = Hyprland.activeToplevel
    var windows = []
    for (var i = 0; i < toplevels.length; i++) {
      var tl = toplevels[i]
      // Hyprland's client list also has unmanaged X11 menus and popups. Only
      // app windows get a toplevel handle, so only they become icons.
      if (!tl.wayland) continue
      var ipc = tl.lastIpcObject || {}
      var ws = tl.workspace
      windows.push({
        address: String(tl.address),
        appId: root.cfg.agentIcons ? Model.agentAppId(root.appIdOf(tl), tl.title) : root.appIdOf(tl),
        title: String(tl.title || ""),
        focused: activeToplevel ? tl === activeToplevel : !!(tl.wayland && tl.wayland.activated),
        at: ipc.at && ipc.at.length === 2 ? [ipc.at[0], ipc.at[1]] : null,
        size: ipc.size && ipc.size.length === 2 ? [ipc.size[0], ipc.size[1]] : null,
        floating: ipc.floating === true,
        pid: ipc.pid || 0,
        toplevel: tl.wayland,
        workspaceId: ws ? ws.id : -1,
        workspaceName: ws ? ws.name : "",
        ipcWorkspaceName: ipc.workspace ? ipc.workspace.name : "",
        // A plain array, so placementsEqual compares it by content.
        tags: Array.from(ipc.tags || []),
        monitor: ws ? ws.monitor : null
      })
    }
    root.windowSnapshots = windows
    // Most refreshes change nothing. A new value rebuilds every pill, which
    // drops frames in whatever the bar is animating, so only hand one over
    // when something changed.
    var next = Model.windowPlacements(windows, root.windowPlacements)
    if (!Model.placementsEqual(next, root.windowPlacements)) root.windowPlacements = next
  }

  function workspaceArea(mon) {
    return mon ? Model.monitorArea({
      x: mon.x, y: mon.y, width: mon.width, height: mon.height, scale: mon.scale,
      transform: mon.lastIpcObject ? mon.lastIpcObject.transform : 0,
      reserved: mon.lastIpcObject ? mon.lastIpcObject.reserved : null
    }) : null
  }

  // Minimized windows still occupy their original workspace, even when it no
  // longer exists in Hyprland because its last visible window was minimized.
  readonly property var workspaceMap: {
    var values = Hyprland.workspaces.values
    var perMonitor = cfg.perMonitor && root.monitor !== null
    var map = ({})
    var workspaceMonitors = ({})
    for (var i = 0; i < values.length; i++) {
      var ws = values[i]
      if (ws.id <= 0) continue
      workspaceMonitors[ws.id] = ws.monitor
      if (perMonitor && ws.monitor !== root.monitor) continue
      map[ws.id] = { id: ws.id, windows: [], area: root.workspaceArea(ws.monitor) }
    }
    for (var key in root.windowPlacements) {
      var window = root.windowPlacements[key]
      var id = window.workspaceId
      var mon = workspaceMonitors[id] || window.monitor
      if (perMonitor && mon !== root.monitor) continue
      if (!map[id]) map[id] = { id: id, windows: [], area: root.workspaceArea(mon) }
      map[id].windows.push(window)
    }
    for (var id in map) map[id].windows = Model.sortWindows(map[id].windows)
    return map
  }

  readonly property var workspaceIds: {
    var occupied = ({})
    for (var id in workspaceMap) occupied[id] = workspaceMap[id].windows.length
    var active = root.currentWorkspaceId > 0 ? [root.currentWorkspaceId] : []
    return Model.workspaceIds(occupied, active, cfg.persistentWorkspaces, cfg.hideEmpty, root.workspaceBlock, root.alwaysShowIds)
  }

  function focusWorkspace(id) {
    if (root.workspaceBlock >= 0 && Model.workspaceBlockOf(id) === root.workspaceBlock) {
      var expression = "o.workspaces.focus(" + Model.workspaceSlotOf(id) + ", " + JSON.stringify(root.monitor.name) + ")"
      run("hyprctl dispatch " + Util.shellQuote(expression))
      return
    }
    run("hyprctl dispatch " + Util.shellQuote("hl.dsp.focus({ workspace = \"" + id + "\" })"))
  }

  function focusWindow(address) {
    root.rememberFocusedWindow()
    var key = Model.normalizeAddress(address)
    root.pendingWindowFocus = key === root.backgroundWindowAddress() ? "" : key
    if (root.pendingWindowFocus) windowFocusTimeout.restart()
    else {
      windowFocusTimeout.stop()
      root.rememberFocusedWindow()
    }
    var target = "address:0x" + key
    var placement = root.windowPlacements[key]
    var restoring = placement && placement.minimized
    var lua = Model.focusWindowLua(target, {
      keepPointer: !root.cfg.movePointer,
      keepScratchpad: root.cfg.keepScratchpad,
      event: root.moduleName + ":background:" + key,
      restoreWorkspace: restoring ? placement.workspaceId : 0
    })
    var dispatch = "(hyprctl dispatch " + Util.shellQuote("hl.dsp.focus({ window = \"" + target + "\" })")
      + " >/dev/null 2>&1 || hyprctl dispatch focuswindow " + Util.shellQuote(target) + ")"
      + " && (hyprctl dispatch " + Util.shellQuote("hl.dsp.window.alter_zorder({ window = \"" + target + "\", mode = \"top\" })")
      + " >/dev/null 2>&1 || hyprctl dispatch alterzorder " + Util.shellQuote("top," + target) + ")"
    // eval exits 0 on errors too, so anything but its "ok" reply (a hyprlang
    // config, a window that just closed) falls back to the plain dispatchers.
    var evalOk = "[ \"$(hyprctl eval " + Util.shellQuote(lua) + " 2>&1)\" = ok ]"
    var command = evalOk + " || " + dispatch
    if (restoring) {
      // Leave special:minimized before either focus path. The parentheses
      // keep a failed move from falling through into focus, which would
      // toggle the minimized overlay, and keep a successful eval from also
      // running the dispatcher fallback.
      var restore = "hl.dsp.window.move({ workspace = \"" + placement.workspaceId + "\", follow = false, window = \"" + target + "\" })"
      command = "hyprctl dispatch " + Util.shellQuote(restore) + " && ( " + evalOk + " || ( " + dispatch + " ) )"
    }
    run(command)
  }

  function closeWindow(address) {
    var target = "address:0x" + Model.normalizeAddress(address)
    run("hyprctl dispatch " + Util.shellQuote("hl.dsp.window.close({ window = \"" + target + "\" })")
      + " >/dev/null 2>&1 || hyprctl dispatch closewindow " + Util.shellQuote(target))
  }

  function clickWorkspace(id) {
    if (id === root.currentWorkspaceId) {
      if (root.cfg.activeClick === "previous" && root.previousWorkspaceId > 0) focusWorkspace(root.previousWorkspaceId)
      return
    }
    focusWorkspace(id)
  }

  function activateItem(item) {
    root.hidePreview()
    root.rememberFocusedWindow()
    var target = Model.iconClickTarget(item, root.cfg.activeIconClick,
      root.windowFocusHistory, root.liveWindowAddresses())
    if (target) focusWindow(target)
  }

  function scrollBy(delta) {
    if (!cfg.scrollSwitch || delta === 0) return
    var next = Model.stepWorkspace(root.workspaceIds, root.currentWorkspaceId, delta < 0 ? 1 : -1)
    if (next !== root.currentWorkspaceId) focusWorkspace(next)
  }

  function showTip(target, text) {
    if (root.bar && root.cfg.tooltips && text) root.bar.showTooltip(target, text)
  }

  function hideTip(target) {
    if (root.bar) root.bar.hideTooltip(target)
  }

  function run(command) {
    if (root.bar && typeof root.bar.run === "function") root.bar.run(command)
    else Quickshell.execDetached(["bash", "-c", command])
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      switch (event.name) {
      case "custom":
        var prefix = root.moduleName + ":background:"
        if (event.data.indexOf(prefix) === 0) root.rememberFocusedWindow(event.data.slice(prefix.length))
        break
      case "urgent":
        root.setUrgent(event.data, true)
        break
      case "activewindowv2":
        // Use the event's window even if activeToplevel has already changed.
        root.rememberFocusedWindow(event.data)
        root.hideHeldNumbers()
        root.setUrgent(event.data, false)
        // Hyprland repeats this event each time the focused window retitles
        // itself, as agent terminals do several times a second.
        if (event.data !== root.lastActiveEvent) root.refreshForEvent()
        root.lastActiveEvent = event.data
        break
      case "closewindow":
        root.hideHeldNumbers()
        root.setUrgent(event.data, false)
        root.refreshForEvent()
        break
      case "configreloaded":
      case "monitoradded":
      case "monitoraddedv2":
      case "monitorremoved":
      case "monitorremovedv2":
        root.loadWorkspaceRules()
        // fall through
      case "moveworkspace":
      case "moveworkspacev2":
      case "changeworkspaceid":
      case "renameworkspace":
        // Omarchy 4.5's per-monitor workspaces move and renumber workspaces
        // on every monitor change and config reload; Quickshell only learns
        // the result by asking Hyprland again.
        root.syncMonitors()
        break
      case "workspace":
      case "workspacev2":
        // Quickshell credits every workspace switch to the focused monitor,
        // since the event doesn't name one, so a switch on another monitor
        // (Omarchy's reconcile, a bar click, wake) lands on the wrong bar.
        // Every bar shares the answer, so only the focused one asks.
        if (root.monitor && root.monitor.focused) root.syncMonitors()
        root.hideHeldNumbers()
        break
      case "openlayer":
        // The Super release binding can be missed after another Super
        // shortcut, so also hide the numbers on the next Hyprland event
        // (workspace switch, launcher/menu opening, window focus/open/close).
        root.hideHeldNumbers()
        break
      case "openwindow":
        root.hideHeldNumbers()
        root.refreshForEvent()
        break
      case "movewindow":
      case "movewindowv2":
      case "changefloatingmode":
        // Not windowtitle: Quickshell keeps toplevel titles current itself.
        root.refreshForEvent()
        break
      }
    }
  }

  // Ask Hyprland which workspace each monitor shows and where each workspace
  // lives, now and once more after a burst (a reconcile dispatches several
  // moves in a row), so the last answer postdates the last change.
  function syncMonitors() {
    Hyprland.refreshMonitors()
    Hyprland.refreshWorkspaces()
    syncTrailing.restart()
  }

  Timer {
    id: syncTrailing
    interval: 300
    onTriggered: {
      Hyprland.refreshMonitors()
      Hyprland.refreshWorkspaces()
      revisionBump.restart()
    }
  }

  // Hyprland's window list is shared by every bar, so only the first bar
  // refreshes it for Hyprland's events; the others see the same windows update.
  function refreshForEvent() {
    var items = root.bar && typeof root.bar.moduleWidgets === "function" ? root.bar.moduleWidgets(root.moduleName) : []
    if (items.indexOf(root) <= 0) refreshDebounce.restart()
  }

  Timer {
    id: refreshDebounce
    interval: 120
    onTriggered: {
      Hyprland.refreshToplevels()
      revisionBump.restart()
    }
  }

  Timer {
    id: revisionBump
    interval: 80
    onTriggered: root.revision++
  }

  // ------------------------------------------------------------ app icons

  property var iconIndex: ({})
  property var pendingIconIndex: ({})
  property var iconCache: ({})
  property int iconRevision: 0

  function findDesktopEntry(appId) {
    if (!appId) return null
    var candidates = Model.appIdCandidates(appId)
    for (var c = 0; c < candidates.length; c++) {
      var byId = DesktopEntries.byId(candidates[c])
      if (byId) return byId
    }
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry

    // Web apps: match the window's host and path, not the host alone, so
    // apps sharing a host keep their own entries.
    if (Model.webAppKey(appId) === "") return null
    var apps = DesktopEntries.applications.values
    var execs = []
    for (var i = 0; i < apps.length; i++) execs.push(String(apps[i].execString || ""))
    var index = Model.webAppEntryIndex(appId, execs)
    return index >= 0 ? apps[index] : null
  }

  function iconUrl(name) {
    var value = String(name || "")
    if (value === "") return ""
    if (value.indexOf("file://") === 0 || value.indexOf("image://") === 0) return value
    if (value.charAt(0) === "/") return Util.fileUrl(value)
    // The icon theme first, like the rest of the desktop. The disk index
    // ranks any SVG in any theme above the theme's own PNG, so it is only
    // the fallback for icons the theme can't find.
    var themed = Quickshell.iconPath(value, true)
    if (themed) return themed
    var indexed = root.iconIndex[value]
    return indexed ? Util.fileUrl(indexed) : ""
  }

  // Returns { source, name } for a window; cached until icons rescan. The
  // title matters for windows the shell itself hosts: they all report
  // org.quickshell, a NoDisplay entry, while the title names the app inside,
  // e.g. "Omamail" is omamail.desktop, so the window keeps its own icon.
  function appInfo(appId, title) {
    root.iconRevision
    var agent = Model.agentFor(appId)
    if (agent) return { source: Qt.resolvedUrl("assets/" + agent.icon + (agent.light && root.lightBar ? "-light" : "") + ".svg"), name: agent.name }
    var key = Model.appKey(appId)
    var label = String(title || "")
    // A plain Chromium window shows its active tab's favicon when chromiumFavicons is enabled.
    if (root.cfg.chromiumFavicons && key === "chromium" && root.faviconMap[label]) {
      return { source: Util.fileUrl(root.faviconMap[label]), name: "Chromium" }
    }
    // The shell hosts more than one app under its own id, so the title, not
    // the id, tells those windows apart; only they cache under a title key.
    var shellKey = key === "org.quickshell" && label !== ""
    var cacheKey = shellKey ? key + "\u0000" + label.toLowerCase() : key
    var cached = root.iconCache[cacheKey]
    if (cached) return cached

    var entry = findDesktopEntry(appId)
    if (shellKey) {
      var titled = findDesktopEntry(label)
      if (titled && !titled.noDisplay) entry = titled
    }
    var source = iconUrl(entry && entry.icon ? entry.icon : appId)
    if (source === "" && key !== appId) source = iconUrl(key)
    // "nameless": no desktop entry names this app, so `name` is the raw class
    // (e.g. Omarchy's "TUI.tile" shared by every terminal app).
    var nameless = !(entry && entry.name)
    var info = { source: source, name: nameless ? String(appId || "") : String(entry.name), nameless: nameless }
    root.iconCache[cacheKey] = info
    return info
  }

  function invalidateIcons() {
    root.iconCache = ({})
    root.iconRevision++
  }

  function indexIconLine(line) {
    var path = String(line || "").trim()
    if (path === "") return
    var name = Model.iconNameFromPath(path)
    var existing = root.pendingIconIndex[name]
    if (!existing || Model.iconPathScore(path) > Model.iconPathScore(existing))
      root.pendingIconIndex[name] = path
  }

  // Chromium window title -> favicon PNG of the tab, via scripts/chromium-favicon (it reads Chromium's
  // history and favicon files, copied first because Chromium locks them).
  property var faviconMap: ({})
  property var faviconPending: ({})
  property string faviconTitles: ""
  readonly property string faviconScript: Qt.resolvedUrl("scripts/chromium-favicon").toString().replace("file://", "")

  function scanFavicons() {
    if (!root.cfg.chromiumFavicons) return
    var titles = []
    for (var id in workspaceMap) {
      var wins = workspaceMap[id].windows
      for (var i = 0; i < wins.length; i++) {
        if (Model.appKey(wins[i].appId) === "chromium" && wins[i].title !== "" &&
            !root.faviconMap[wins[i].title] && titles.indexOf(wins[i].title) < 0)
          titles.push(wins[i].title)
      }
    }
    var joined = titles.join("\u0000")
    if (joined === root.faviconTitles || faviconScan.running) return
    root.faviconTitles = joined
    faviconScan.command = [root.faviconScript].concat(titles)
    faviconScan.running = titles.length > 0
  }

  onWorkspaceMapChanged: faviconDebounce.restart()

  readonly property bool faviconsOn: cfg.chromiumFavicons
  onFaviconsOnChanged: { faviconDebounce.restart(); root.invalidateIcons() }

  Timer {
    id: faviconDebounce
    interval: 400
    onTriggered: root.scanFavicons()
  }

  Process {
    id: faviconScan
    stdout: SplitParser {
      onRead: function(line) {
        var tab = line.lastIndexOf("\t")
        if (tab > 0) root.faviconPending[line.substring(0, tab)] = line.substring(tab + 1)
      }
    }
    onStarted: root.faviconPending = ({})
    onExited: {
      var merged = ({})
      for (var title in root.faviconMap) merged[title] = root.faviconMap[title]
      for (var title in root.faviconPending) merged[title] = root.faviconPending[title]
      root.faviconMap = merged
      root.invalidateIcons()
      faviconDebounce.restart()
    }
  }

  Process {
    id: iconScan
    // Non-login shell on purpose: a login shell can touch ~/.local/share and
    // retrigger desktop-entry watchers.
    command: ["bash", "-c", [
      'dirs="$HOME/.icons $HOME/.local/share/icons";',
      'IFS=":"; for d in ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do dirs="$dirs $d/icons"; done; unset IFS;',
      'for base in $dirs; do [[ -d $base ]] && find "$base" -path "*/apps/*" \\( -name "*.svg" -o -name "*.png" \\) 2>/dev/null; done;',
      'find /usr/share/pixmaps -maxdepth 1 \\( -name "*.svg" -o -name "*.png" \\) 2>/dev/null'
    ].join(" ")]
    stdout: SplitParser { onRead: function(line) { root.indexIconLine(line) } }
    onStarted: root.pendingIconIndex = ({})
    onExited: {
      root.iconIndex = root.pendingIconIndex
      root.invalidateIcons()
      // Deferred so the process has fully stopped before it is started again.
      if (root.iconRescanPending) Qt.callLater(root.rescanIcons)
    }
  }

  // A scan already running may have passed the directory a new icon landed
  // in, so a request during one queues another for when it exits.
  property bool iconRescanPending: false

  function rescanIcons() {
    root.iconRescanPending = iconScan.running
    if (!iconScan.running) iconScan.running = true
  }

  Connections {
    target: DesktopEntries
    function onApplicationsChanged() { iconDebounce.restart() }
  }

  Timer {
    id: iconDebounce
    interval: 1500
    // New entries usually bring their icons, e.g. `omarchy webapp install`
    // saves one under ~/.local/share/icons, a directory that may not have
    // existed at startup. The scan invalidates the cache when it exits.
    onTriggered: root.rescanIcons()
  }

  Component.onCompleted: {
    root.updateWindowSnapshots()
    root.rememberFocusedWindow()
    // Touching the list starts Quickshell's desktop-entry scan.
    DesktopEntries.applications.values
    iconScan.running = true
    faviconDebounce.restart()
    Hyprland.refreshToplevels()
    root.syncMonitors()
    root.loadWorkspaceRules()
  }

  // ------------------------------------------------------------ previews

  // Hovering a workspace pill shows a live miniature of it. One
  // card serves every pill and slides between them.
  property int previewWorkspaceId: -1
  property Item previewPill: null
  property bool previewWanted: false
  property string highlightAddress: ""
  property var highlightAddresses: []
  property int highlightWorkspaceId: -1
  property bool previewHandoffPending: false
  property string handoffCandidate: ""

  function clearPreviewHighlight() {
    root.highlightAddress = ""
    root.highlightAddresses = []
    root.highlightWorkspaceId = -1
    root.previewHandoffPending = false
    root.handoffCandidate = ""
    handoffTimer.stop()
  }

  // Hover selection inside the preview; a group that doesn't hold the
  // window is dropped. The selection is kept after the pointer leaves, so
  // overlapping thumbnails cannot swap back under it as their z-order changes.
  function selectThumbnail(address) {
    root.previewHandoffPending = false
    root.handoffCandidate = ""
    handoffTimer.stop()
    root.highlightWorkspaceId = root.previewWorkspaceId
    if (root.highlightAddresses.indexOf(address) === -1) root.highlightAddresses = []
    root.highlightAddress = address
  }

  // On the way from an app icon to its thumbnail the pointer can cross
  // another thumbnail's exposed edge, which must not take the selection.
  // Resting on that thumbnail means the pointer went there on purpose.
  Timer {
    id: handoffTimer
    interval: 300
    onTriggered: if (root.previewHandoffPending && root.handoffCandidate) root.selectThumbnail(root.handoffCandidate)
  }

  onPreviewWorkspaceIdChanged: {
    if (root.highlightWorkspaceId !== root.previewWorkspaceId) root.clearPreviewHighlight()
  }

  readonly property bool previewOpen: previewWanted && previewWorkspaceId > 0 && !root.opened
    && root.cfg.previews && !!root.workspaceMap[previewWorkspaceId]
    && root.workspaceMap[previewWorkspaceId].windows.length > 0

  function hoverPreviewAllowed(pill) {
    return root.cfg.previews && !!pill && pill.occupied
      && (root.cfg.previewActive || pill.workspaceId !== root.currentWorkspaceId)
  }

  onCfgChanged: {
    if (root.previewWanted && (!root.cfg.previews
        || (!root.cfg.previewActive && root.previewWorkspaceId === root.currentWorkspaceId)))
      root.hidePreview()
  }

  function pillHovered(pill, hovered) {
    if (!root.cfg.previews) return
    if (hovered && root.hoverPreviewAllowed(pill)) {
      previewHideTimer.stop()
      root.previewPill = pill
      // Re-read positions before the miniature draws them, but only when they
      // can have changed unannounced: the refresh lands in the middle of the
      // pill's expand animation.
      if (root.mayHaveMoved(pill.workspace)) refreshDebounce.restart()
      if (root.previewOpen) {
        // Already showing: follow the pointer right away.
        root.previewWorkspaceId = pill.workspaceId
        root.placePreviewAnchor(true)
      } else {
        previewShowTimer.restart()
      }
    } else if (!hovered) {
      previewShowTimer.stop()
      previewHideTimer.restart()
    }
  }

  function hidePreview() {
    previewShowTimer.stop()
    previewHideTimer.stop()
    peekTimer.stop()
    root.previewWanted = false
    root.clearPreviewHighlight()
  }

  // Hyprland sends no event when a floating window moves, or when a workspace
  // on screen lays out again (a resize, a swap, a gap change). A workspace off
  // screen keeps its layout, and leaving one moves focus, which refreshes.
  function mayHaveMoved(workspace) {
    return workspace.windows.some(function(w) { return w.floating })
      || Hyprland.monitors.values.some(function(m) { return m.activeWorkspace && m.activeWorkspace.id === workspace.id })
  }

  function placePreviewAnchor(animate) {
    var pill = root.previewPill
    if (!pill) return
    var p = pill.mapToItem(root, 0, 0)
    previewAnchor.animate = animate
    previewAnchor.x = p.x
    previewAnchor.y = p.y
    previewAnchor.width = pill.width
    previewAnchor.height = pill.height
  }

  Timer {
    id: previewShowTimer
    interval: 380
    onTriggered: {
      if (!root.hoverPreviewAllowed(root.previewPill)) return
      root.previewWorkspaceId = root.previewPill.workspaceId
      root.placePreviewAnchor(false)
      root.previewWanted = true
    }
  }

  Timer {
    id: previewHideTimer
    interval: 200
    onTriggered: {
      if (!preview.containsMouse && !(root.previewPill && root.previewPill.hovered)) root.hidePreview()
    }
  }

  // Opens the preview for a workspace without hovering, e.g. from a
  // keybinding. Closes on its own unless the pointer moves onto the card.
  function peek(id) {
    var idx = root.workspaceIds.indexOf(Number(id))
    var pill = idx >= 0 ? pillRepeater.itemAt(idx) : null
    if (!pill || !pill.occupied) return false
    previewHideTimer.stop()
    if (root.mayHaveMoved(pill.workspace)) refreshDebounce.restart()
    root.previewPill = pill
    root.previewWorkspaceId = pill.workspaceId
    root.placePreviewAnchor(root.previewOpen)
    root.previewWanted = true
    peekTimer.restart()
    return true
  }

  Timer {
    id: peekTimer
    interval: 2500
    onTriggered: if (!preview.containsMouse) root.hidePreview()
  }

  onOpenedChanged: if (opened) hidePreview()

  // ------------------------------------------------------------ IPC

  function setNumbersHeld(held) {
    if (held && !root.cfg.holdSuperNumbers) return
    root.superHeld = held
  }

  function hideHeldNumbers() {
    if (root.superHeld) root.superHeld = false
  }

  // One IPC handler serves every monitor's bar, so relay to all of them.
  function relayNumbers(held) {
    var items = root.bar && typeof root.bar.moduleWidgets === "function" ? root.bar.moduleWidgets(root.moduleName) : [root]
    if (items.indexOf(root) === -1) items = items.concat([root])
    for (var i = 0; i < items.length; i++) if (items[i] && typeof items[i].setNumbersHeld === "function") items[i].setNumbersHeld(held)
  }

  IpcHandler {
    target: "tornikegomareli.spaces"

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function showNumbers(): void { root.relayNumbers(true) }
    function hideNumbers(): void { root.relayNumbers(false) }
    function peek(workspace: string): string { return root.peek(workspace) ? "ok" : "empty" }
    function agent(session: string, state: string, pids: string): void {
      // One IPC handler serves every monitor's bar, so relay to all of them.
      var items = root.bar && typeof root.bar.moduleWidgets === "function" ? root.bar.moduleWidgets(root.moduleName) : [root]
      if (items.indexOf(root) === -1) items = items.concat([root])
      for (var i = 0; i < items.length; i++) if (items[i] && typeof items[i].applyAgent === "function") items[i].applyAgent(session, state, pids)
    }
  }

  // ------------------------------------------------------------ bar widget

  implicitWidth: vertical ? barSize : pillFlow.implicitWidth + trailingGap
  implicitHeight: vertical ? pillFlow.implicitHeight : barSize

  HoverHandler { id: widgetHover }

  // Right-click anywhere opens settings; wheel steps workspaces. Pills and
  // icons only take the left button, so other buttons fall through to here.
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.RightButton | Qt.MiddleButton
    onClicked: function(mouse) { if (mouse.button === Qt.RightButton) root.toggle() }
    onWheel: function(wheel) { root.scrollBy(wheel.angleDelta.y || wheel.angleDelta.x) }
  }

  Grid {
    id: pillFlow
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.leftMargin: root.vertical ? Math.round((root.barSize - root.pillThickness) / 2) : 0
    anchors.topMargin: root.vertical ? 0 : Math.round((root.barSize - root.pillThickness) / 2)
    columns: root.vertical ? 1 : Math.max(1, root.workspaceIds.length + 1)
    spacing: Style.space(root.metrics.gap)

    // Reserve the leading slot so workspace expansion cannot move the target.
    // Hover mode only fades the artwork; its hit area stays the same size.
    Item {
      id: gear
      objectName: "spacesSettingsGear"
      readonly property bool shown: root.opened || root.cfg.settingsButton === "always"
        || (root.cfg.settingsButton === "hover" && root.widgetHovered)
      readonly property real size: Math.max(root.pillThickness, Style.space(28))
      visible: root.cfg.settingsButton !== "never"
      implicitWidth: root.vertical ? root.pillThickness : size
      implicitHeight: root.vertical ? size : root.pillThickness
      width: implicitWidth
      height: implicitHeight
      opacity: shown ? 1 : 0
      Behavior on opacity { enabled: root.dur > 0; NumberAnimation { duration: root.dur } }

      Rectangle {
        anchors.fill: parent
        radius: root.pillRadius
        color: root.opened ? root.activeFill() : gearMouse.containsMouse ? Util.alpha(root.fg, 0.12) : "transparent"
        Behavior on color { enabled: root.fastDur > 0; ColorAnimation { duration: root.fastDur } }
      }

      Text {
        anchors.centerIn: parent
        text: "\uf013"
        color: root.opened ? root.activeText() : root.fg
        opacity: root.opened || gearMouse.containsMouse ? 1 : 0.6
        rotation: root.opened ? 90 : 0
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        Behavior on rotation { enabled: root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }
      }

      MouseArea {
        id: gearMouse
        anchors.fill: parent
        // Use the full bar thickness for the pointer target.
        anchors.leftMargin: root.vertical ? -(root.barSize - root.pillThickness) / 2 : 0
        anchors.rightMargin: anchors.leftMargin
        anchors.topMargin: root.vertical ? 0 : -(root.barSize - root.pillThickness) / 2
        anchors.bottomMargin: anchors.topMargin
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle()
        onContainsMouseChanged: containsMouse ? root.showTip(gear, "Spaces settings") : root.hideTip(gear)
      }
    }

    Repeater {
      id: pillRepeater
      model: ScriptModel { values: root.workspaceIds }

      delegate: Item {
        id: pill

        required property var modelData
        readonly property int workspaceId: Number(modelData)
        readonly property var workspace: root.workspaceMap[workspaceId] || ({ id: workspaceId, windows: [] })
        readonly property bool active: workspaceId === root.currentWorkspaceId
        readonly property bool occupied: workspace.windows.length > 0
        readonly property bool hovered: pillHover.hovered || pillMouse.containsMouse
        onHoveredChanged: root.pillHovered(pill, hovered)
        readonly property bool showApps: Model.showsApps(root.cfg, occupied, active, hovered)
        readonly property bool urgent: {
          if (active) return false
          if (root.agentStateFor(workspace.windows.map(function(w) { return w.address })) === "waiting") return true
          if (!root.cfg.urgentHighlight) return false
          for (var i = 0; i < workspace.windows.length; i++)
            if (root.isUrgent(workspace.windows[i].address)) return true
          return false
        }
        readonly property var iconData: Model.iconItems(workspace.windows, root.cfg.groupApps, root.cfg.maxIcons)
        readonly property var itemMap: {
          var map = ({})
          for (var i = 0; i < iconData.items.length; i++) map[iconData.items[i].key] = iconData.items[i]
          return map
        }
        readonly property var itemKeys: iconData.items.map(function(item) { return item.key })
        readonly property color textColor: active ? root.activeText() : root.fg
        // Custom icon first; the pill keeps its number/glyph label when none
        // is set. Held Super always shows plain numbers.
        readonly property string label: {
          var custom = Model.workspaceIcon(root.cfg, workspaceId, active)
          if (custom !== "" && !root.numbersVisible) return custom
          return Model.workspaceLabel(
            workspaceId,
            active,
            root.numbersVisible ? "number" : root.cfg.labelStyle,
            root.workspaceBlock
          )
        }
        readonly property real pad: Model.pillPad(root.cfg.pillPadding,
          Model.autoPillPad(Style.space(label === "" ? 3 : root.metrics.pad), root.pillThickness, root.cfg.pillShape))

        // Appear animation lives on the delegate: positioner add transitions
        // can be interrupted and leave items stuck half faded. No binding on
        // root.dur: changing the animation speed would hide every pill.
        property real appear: 1
        opacity: appear
        scale: 0.6 + 0.4 * appear
        Component.onCompleted: if (root.dur > 0) { appear = 0; pillAppear.start() }
        NumberAnimation { id: pillAppear; target: pill; property: "appear"; to: 1; duration: root.dur; easing.type: Easing.OutBack }

        width: implicitWidth
        height: implicitHeight
        implicitWidth: root.vertical ? root.pillThickness : content.implicitWidth + pad * 2
        implicitHeight: root.vertical ? content.implicitHeight + pad * 2 : root.pillThickness

        Behavior on implicitWidth { enabled: root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }
        Behavior on implicitHeight { enabled: root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }

        // Urgent pulse, under the regular fill so the active style still reads.
        Rectangle {
          id: urgentGlow
          anchors.fill: parent
          radius: root.pillRadius
          color: root.bar ? root.bar.urgent : Commons.Color.urgent
          opacity: 0
          visible: pill.urgent

          // Stepped glow (a few repaints/s instead of every frame).
          Timer {
            running: pill.urgent
            interval: 700
            repeat: true
            triggeredOnStart: true
            onTriggered: urgentGlow.opacity = urgentGlow.opacity > 0.3 ? 0.15 : 0.55
            onRunningChanged: if (!running) urgentGlow.opacity = 0
          }
        }

        Rectangle {
          anchors.fill: parent
          radius: root.pillRadius
          color: pill.active ? root.activeFill()
            : root.cfg.pillBackground
              // Theme colours: Omarchy's own hover and idle fills.
              ? (pill.hovered ? (root.themeFills ? Style.hoverFillFor(root.fg, Commons.Color.accent, Commons.Color.urgent) : Util.alpha(root.fg, 0.12))
                : pill.occupied ? (root.themeFills ? Style.normalFillFor(root.fg, Commons.Color.accent, Commons.Color.urgent) : Util.alpha(root.fg, 0.06))
                : "transparent")
              : "transparent"
          // Optional outline so a pill's number and icons read as one box. It follows the icons: only pills
          // that show them get it, so with the default "hover" setting that is just the active workspace.
          border.width: root.cfg.pillBorder && pill.showApps ? 1 : 0
          border.color: Util.alpha(root.fg, pill.active ? 0.85 : 0.5)
          Behavior on color { enabled: root.fastDur > 0; ColorAnimation { duration: root.fastDur } }
        }

        HoverHandler { id: pillHover }

        // Extend the pointer target to the bar edges while keeping the pill inset.
        MouseArea {
          id: pillMouse
          anchors.fill: parent
          anchors.leftMargin: root.vertical ? -pillFlow.anchors.leftMargin : 0
          anchors.rightMargin: root.vertical ? -(root.width - root.pillThickness - pillFlow.anchors.leftMargin) : 0
          anchors.topMargin: root.vertical ? 0 : -pillFlow.anchors.topMargin
          anchors.bottomMargin: root.vertical ? 0 : -(root.height - root.pillThickness - pillFlow.anchors.topMargin)
          hoverEnabled: true
          acceptedButtons: Qt.LeftButton
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.hidePreview()
            root.clickWorkspace(pill.workspaceId)
          }
          onWheel: function(wheel) { root.scrollBy(wheel.angleDelta.y || wheel.angleDelta.x) }
        }

        Grid {
          id: content
          anchors.centerIn: parent
          columns: root.vertical ? 1 : 2
          horizontalItemAlignment: Grid.AlignHCenter
          verticalItemAlignment: Grid.AlignVCenter
          spacing: pill.label !== "" && iconClip.shownExtent > 0 ? Style.space(5) : 0

          Text {
            visible: pill.label !== ""
            text: pill.label
            textFormat: Text.PlainText
            color: pill.textColor
            opacity: pill.occupied || pill.active ? 1 : 0.5
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            font.bold: pill.active && root.cfg.boldActive
            Behavior on color { enabled: root.fastDur > 0; ColorAnimation { duration: root.fastDur } }
            Behavior on opacity { enabled: root.fastDur > 0; NumberAnimation { duration: root.fastDur } }

            // In the Windows preview style, the number shows every window
            // again after an app icon narrowed the cards to one app. It sits
            // beside the icons, off the path from an icon into the preview.
            HoverHandler {
              onHoveredChanged: if (hovered && root.cfg.previewStyle === "windows"
                && root.highlightWorkspaceId === pill.workspaceId) root.clearPreviewHighlight()
            }
          }

          // The icon strip is clipped and its extent animates, so icons slide
          // out of the pill rather than popping in.
          Item {
            id: iconClip
            readonly property real fullExtent: root.vertical ? icons.implicitHeight : icons.implicitWidth
            property real shownExtent: pill.showApps ? fullExtent : 0
            Behavior on shownExtent { enabled: root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }

            implicitWidth: root.vertical ? icons.implicitWidth : shownExtent
            implicitHeight: root.vertical ? shownExtent : icons.implicitHeight
            clip: true
            opacity: pill.showApps ? 1 : 0
            Behavior on opacity { enabled: root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }

            Grid {
              id: icons
              columns: root.vertical ? 1 : Math.max(1, pill.itemKeys.length + 1)
              spacing: Style.space(root.metrics.iconGap)
              verticalItemAlignment: Grid.AlignVCenter
              horizontalItemAlignment: Grid.AlignHCenter

              move: Transition {
                enabled: root.dur > 0
                NumberAnimation { properties: "x,y"; duration: root.dur; easing.type: Easing.OutCubic }
              }

              Repeater {
                model: ScriptModel { values: pill.itemKeys }

                delegate: Item {
                  id: appIcon

                  required property var modelData
                  readonly property var item: pill.itemMap[modelData] || null
                  readonly property var info: item ? root.appInfo(item.appId, item.title) : ({ source: "", name: "" })
                  readonly property bool focusedHere: !!item && item.focused && pill.active
                  readonly property bool highlightFocused: focusedHere && pill.itemKeys.length > 1
                  readonly property bool flat: root.cfg.iconHighlight === "dot"
                  readonly property string titleText: root.cfg.focusedTitle && focusedHere && !root.vertical
                    ? Model.focusedLabel(item, info.nameless && item.title ? "" : info.name, root.cfg.titleLength) : ""
                  readonly property bool hovered: iconMouse.containsMouse
                  readonly property string agentState: item ? root.agentStateFor(item.addresses) : ""

                  implicitWidth: iconRow.implicitWidth + Style.space(4)
                  // Dot mode grows the box evenly, so the clipped strip leaves
                  // room for the dot without moving the icon.
                  implicitHeight: Math.max(root.iconPx, iconRow.implicitHeight) + Style.space(flat ? 8 : 4)
                  width: implicitWidth
                  height: implicitHeight
                  // A minimized window stays dimmed, including while the pointer is on it.
                  property real dim: item && item.minimized ? 0.4 : (root.cfg.dimUnfocused && pill.active && !focusedHere && !hovered ? 0.5 : 1)
                  Behavior on dim { enabled: root.fastDur > 0; NumberAnimation { duration: root.fastDur } }
                  property real appear: 1
                  opacity: Math.min(1, appear)
                  scale: 0.4 + 0.6 * appear
                  Component.onCompleted: if (root.dur > 0) { appear = 0; iconAppear.start() }
                  NumberAnimation { id: iconAppear; target: appIcon; property: "appear"; to: 1; duration: root.dur; easing.type: Easing.OutBack }
                  Behavior on implicitWidth { enabled: root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }

                  Rectangle {
                    anchors.fill: parent
                    radius: Style.cornerRadius > 0 ? Style.space(5) : 0
                    color: !appIcon.flat && (appIcon.highlightFocused || appIcon.hovered) ? Util.alpha(pill.textColor, 0.18) : "transparent"
                    Behavior on color { enabled: root.fastDur > 0; ColorAnimation { duration: root.fastDur } }
                  }

                  // Dock-style dot under the focused app, in place of the tile.
                  // The accent would vanish on an accent pill, so other styles
                  // use the pill's text colour.
                  Rectangle {
                    visible: appIcon.flat && appIcon.highlightFocused
                    x: iconRow.x + Math.round((root.iconPx - width) / 2)
                    y: Math.round(iconRow.y + root.iconPx + Style.space(1))
                    width: Math.round(Style.space(5))
                    height: Math.max(2, Math.round(Style.space(2)))
                    radius: height / 2
                    color: root.cfg.activeStyle === "subtle" ? Commons.Color.accent : pill.textColor
                  }

                  Row {
                    id: iconRow
                    anchors.centerIn: parent
                    spacing: Style.space(4)

                    Item {
                      width: root.iconPx
                      height: root.iconPx
                      scale: appIcon.hovered ? 1.12 : 1
                      Behavior on scale { enabled: root.fastDur > 0; NumberAnimation { duration: root.fastDur; easing.type: Easing.OutCubic } }

                      Image {
                        id: iconImage
                        anchors.fill: parent
                        source: appIcon.info.source
                        // Whole-number scales: decode at 2x the drawn
                        // device-pixel size. Bilinear sampling then averages an
                        // exact 2x2 block per pixel, which is crisper than a 1:1
                        // decode and, unlike 3x without mipmaps, skips no texels.
                        // Fractional scales (1.25, 1.5) keep the 3x decode, which
                        // stays sharper there than a 1:1 decode.
                        readonly property real dpr: Window.window ? Window.window.devicePixelRatio : 1
                        readonly property int decodePx: Math.round(root.iconPx * (dpr === Math.round(dpr) ? dpr * 2 : 3))
                        sourceSize.width: decodePx
                        sourceSize.height: decodePx
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        // mipmap softens at this size, and nothing here is
                        // downscaled far enough to need it.
                        mipmap: false
                        asynchronous: true
                        visible: status === Image.Ready
                        opacity: appIcon.dim
                        layer.enabled: root.cfg.iconStyle === "mono"
                        // Without an explicit size the layer is rasterised at
                        // the item's logical size, throwing the extra detail
                        // away before the effect ever samples it.
                        layer.textureSize: Qt.size(iconImage.decodePx, iconImage.decodePx)
                        layer.smooth: true
                        layer.effect: MultiEffect { saturation: -1.0 }
                      }

                      // Letter tile when no icon could be resolved.
                      Rectangle {
                        anchors.fill: parent
                        visible: iconImage.status !== Image.Ready
                        opacity: appIcon.dim
                        radius: Style.cornerRadius > 0 ? width * 0.25 : 0
                        color: Util.alpha(pill.textColor, 0.2)
                        Text {
                          anchors.centerIn: parent
                          text: Model.fallbackLetter(appIcon.info.name, appIcon.item ? appIcon.item.appId : "")
                          color: pill.textColor
                          font.family: root.fontFamily
                          font.pixelSize: Math.round(root.iconPx * 0.62)
                          font.bold: true
                        }
                      }

                      // Attention dot for windows that asked to be looked at.
                      Rectangle {
                        visible: appIcon.agentState === "" && appIcon.item !== null && appIcon.item.addresses.some(function(a) { return root.isUrgent(a) })
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: -Style.space(2)
                        anchors.topMargin: -Style.space(2)
                        width: Math.max(5, Math.round(root.iconPx * 0.36))
                        height: width
                        radius: width / 2
                        color: root.bar ? root.bar.urgent : Commons.Color.urgent
                        border.width: 1
                        border.color: root.bg
                      }

                      // Agent badge: spinner while working, pulse when it
                      // needs input, check mark when done.
                      Item {
                        id: agentBadge
                        visible: appIcon.agentState !== "" && appIcon.agentState !== "idle"
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: -Style.space(3)
                        anchors.topMargin: -Style.space(2)
                        width: Math.max(8, Math.round(root.iconPx * 0.6))
                        height: width

                        Rectangle {
                          anchors.fill: parent
                          radius: width / 2
                          color: appIcon.agentState === "done" ? Commons.Color.accent
                            : appIcon.agentState === "waiting" ? (root.bar ? root.bar.urgent : Commons.Color.urgent)
                            : root.bg
                        }

                        Canvas {
                          id: spinner
                          anchors.fill: parent
                          anchors.margins: 1.5
                          visible: appIcon.agentState === "working"
                          onPaint: {
                            var ctx = getContext("2d")
                            ctx.reset()
                            ctx.lineWidth = Math.max(1.5, width * 0.18)
                            ctx.lineCap = "round"
                            ctx.strokeStyle = root.fg
                            ctx.beginPath()
                            ctx.arc(width / 2, height / 2, width / 2 - ctx.lineWidth / 2, 0, Math.PI * 1.4)
                            ctx.stroke()
                          }
                          Connections {
                            target: root
                            function onFgChanged() { spinner.requestPaint() }
                          }
                          // Stepped, not a RotationAnimator: an infinite animation repaints
                          // the whole bar every frame (144 fps) while any agent works,
                          // ~15% CPU and a GPU that never idles. 8 steps/s reads the same.
                          Timer {
                            running: spinner.visible
                            interval: 125
                            repeat: true
                            onTriggered: spinner.rotation = (spinner.rotation + 45) % 360
                          }
                        }

                        Text {
                          anchors.centerIn: parent
                          visible: appIcon.agentState === "done" || appIcon.agentState === "waiting"
                          text: appIcon.agentState === "done" ? "\uf00c" : "!"
                          color: root.bg
                          font.family: root.fontFamily
                          font.pixelSize: Math.round(parent.width * 0.62)
                          font.bold: true
                        }

                        // Stepped pulse (2 repaints/s instead of every frame).
                        Timer {
                          running: appIcon.agentState === "waiting"
                          interval: 520
                          repeat: true
                          onTriggered: agentBadge.scale = agentBadge.scale > 1 ? 1 : 1.3
                          onRunningChanged: if (!running) agentBadge.scale = 1
                        }
                      }

                      // Window count for grouped apps.
                      Rectangle {
                        visible: appIcon.item !== null && appIcon.item.count > 1
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: -Style.space(3)
                        anchors.bottomMargin: -Style.space(2)
                        width: Math.max(height, countText.implicitWidth + Style.space(4))
                        height: Math.round(root.iconPx * 0.6)
                        radius: height / 2
                        color: root.fg
                        Text {
                          id: countText
                          anchors.centerIn: parent
                          text: appIcon.item ? String(appIcon.item.count) : ""
                          color: root.bg
                          font.family: root.fontFamily
                          font.pixelSize: Math.max(7, Math.round(root.iconPx * 0.45))
                          font.bold: true
                        }
                      }
                    }

                    Text {
                      visible: appIcon.titleText !== ""
                      opacity: appIcon.dim
                      anchors.verticalCenter: parent.verticalCenter
                      text: appIcon.titleText
                      textFormat: Text.PlainText
                      color: pill.textColor
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                      font.bold: true
                    }
                  }

                  MouseArea {
                    id: iconMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: root.cfg.middleClickClose ? (Qt.LeftButton | Qt.MiddleButton) : Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(mouse) {
                      if (!appIcon.item) return
                      if (mouse.button === Qt.MiddleButton) root.closeWindow(appIcon.item.address)
                      else root.activateItem(appIcon.item)
                    }
                    onWheel: function(wheel) { root.scrollBy(wheel.angleDelta.y || wheel.angleDelta.x) }
                    onContainsMouseChanged: {
                      if (containsMouse && appIcon.item) {
                        // Crossing app icons does not re-enter the workspace
                        // pill. Resume previews after a click dismissed one.
                        if (!root.previewOpen) root.pillHovered(pill, true)
                        root.highlightWorkspaceId = pill.workspaceId
                        root.highlightAddress = appIcon.item.address
                        root.highlightAddresses = appIcon.item.addresses || [appIcon.item.address]
                        root.previewHandoffPending = true
                        var tip = appIcon.item.title || appIcon.info.name
                        if (appIcon.item.count > 1) tip = appIcon.info.name + " (" + appIcon.item.count + " windows)"
                        var agentText = { working: "Agent working", waiting: "Agent needs your input", done: "Agent finished" }[appIcon.agentState]
                        if (agentText) tip = agentText + " \u00b7 " + tip
                        if (!root.previewOpen) root.showTip(appIcon, tip)
                      } else {
                        // Keep the thumbnail raised while crossing into the
                        // preview, including the gap between it and the bar.
                        if (!root.previewOpen && appIcon.item
                            && root.highlightAddress === appIcon.item.address) root.clearPreviewHighlight()
                        root.hideTip(appIcon)
                      }
                    }
                  }
                }
              }

              // "+N" chip for windows beyond maxIcons.
              Text {
                visible: pill.iconData.overflow > 0
                text: "+" + pill.iconData.overflow
                color: pill.textColor
                opacity: 0.8
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
              }
            }
          }
        }
      }
    }


  }

  // ------------------------------------------------------------ preview card

  // Invisible stand-in for the hovered pill. The card anchors to it, so
  // animating it slides the card from pill to pill.
  Item {
    id: previewAnchor
    property bool animate: false
    visible: false

    Behavior on x { enabled: previewAnchor.animate && root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }
    Behavior on y { enabled: previewAnchor.animate && root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }
    onXChanged: if (preview.visible) preview.anchor.updateAnchor()
    onYChanged: if (preview.visible) preview.anchor.updateAnchor()
  }

  // Popup coordination stays out of it: a hover preview must never close
  // another widget's open panel.
  QtObject {
    id: previewBar
    readonly property string position: root.bar ? root.bar.position : "top"
    property var activePopout: null
    function requestPopout(owner) {}
    function releasePopout(owner) {}
  }

  PopupCard {
    id: preview
    anchorItem: previewAnchor
    bar: previewBar
    triggerMode: "hover"
    open: root.previewOpen

    readonly property var workspace: root.workspaceMap[root.previewWorkspaceId] || null
    readonly property var area: workspace ? workspace.area : null
    readonly property real desiredMapWidth: Style.space(Model.previewWidth(root.cfg.previewSize))
    readonly property real horizontalInset: padding * 2 + Style.space(4)
    readonly property real chromeHeight: previewHeader.implicitHeight + previewFooter.implicitHeight
      + previewColumn.spacing * 2 + verticalContentInset
    readonly property var mapSize: Model.previewDimensions(area, desiredMapWidth,
      availableCardWidth > 0 ? Math.max(1, availableCardWidth - horizontalInset) : desiredMapWidth,
      availableCardHeight > 0 ? Math.max(1, availableCardHeight - chromeHeight) : Infinity)
    readonly property real mapWidth: mapSize.width
    readonly property real mapHeight: mapSize.height

    contentWidth: preview.fittedContentWidth(mapWidth + horizontalInset)
    contentHeight: preview.fittedContentHeight(previewColumn.implicitHeight)

    onContainsMouseChanged: {
      if (containsMouse) previewHideTimer.stop()
      else previewHideTimer.restart()
    }

    // Popups get no compositor blur, so the card needs its own opaque fill.
    Rectangle {
      anchors.fill: parent
      anchors.margins: -Math.max(0, preview.padding - Style.space(2))
      radius: Math.max(0, Style.cornerRadius - Style.space(2))
      color: Util.alpha(root.bgPopup, 0.97)
    }

    Column {
      id: previewColumn
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: Style.space(8)
      scale: preview.open ? 1 : 0.96
      transformOrigin: previewBar.position === "bottom" ? Item.Bottom : Item.Top
      Behavior on scale { enabled: root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }

      Item {
        id: previewHeader
        width: preview.mapWidth
        implicitHeight: Math.max(previewTitle.implicitHeight, previewCount.implicitHeight)

        Text {
          id: previewTitle
          anchors.left: parent.left
          anchors.right: previewCount.left
          anchors.rightMargin: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          text: "Workspace " + Model.workspaceLabel(root.previewWorkspaceId, false, "number", root.workspaceBlock)
          textFormat: Text.PlainText
          color: root.fgPopup
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: true
          elide: Text.ElideRight
        }

        Text {
          id: previewCount
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          readonly property int count: preview.workspace ? preview.workspace.windows.length : 0
          text: count + (count === 1 ? " WINDOW" : " WINDOWS")
          color: Util.alpha(root.fgPopup, 0.7)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          font.bold: true
          font.letterSpacing: 1.2
        }
      }

      // The miniature. Rebuilt per workspace so switching pills crossfades.
      Item {
        id: miniature
        width: preview.mapWidth
        height: preview.mapHeight

        Rectangle {
          anchors.fill: parent
          radius: Style.cornerRadius > 0 ? Style.space(6) : 0
          color: Util.alpha(root.fgPopup, 0.05)
          border.width: 1
          border.color: Util.alpha(root.fgPopup, 0.08)
        }

        Loader {
          id: miniatureLoader
          anchors.fill: parent
          active: preview.visible && preview.workspace !== null
          sourceComponent: root.cfg.previewStyle === "windows" ? cardsComponent : miniatureComponent
        }

        Connections {
          target: root
          function onPreviewWorkspaceIdChanged() {
            if (!preview.visible || root.dur === 0) return
            swapAnimation.restart()
          }
        }

        ParallelAnimation {
          id: swapAnimation
          NumberAnimation { target: miniatureLoader; property: "opacity"; from: 0.35; to: 1; duration: root.dur; easing.type: Easing.OutCubic }
          NumberAnimation { target: miniatureLoader; property: "scale"; from: 0.97; to: 1; duration: root.dur; easing.type: Easing.OutCubic }
        }
      }

      Text {
        id: previewFooter
        width: preview.mapWidth
        readonly property var hovered: root.windowByAddress(root.highlightAddress)
        text: hovered ? hovered.title : "Click a window to jump to it"
        textFormat: Text.PlainText
        color: root.fgPopup
        opacity: hovered ? 0.9 : 0.5
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
      }
    }
  }

  function windowByAddress(address) {
    if (!address || !preview.workspace) return null
    var windows = preview.workspace.windows
    for (var i = 0; i < windows.length; i++) if (windows[i].address === address) return windows[i]
    return null
  }

  Component {
    id: miniatureComponent

    Item {
      id: mini
      readonly property var workspace: preview.workspace
      readonly property var layout: workspace
        ? Model.previewLayout(workspace.windows, workspace.area, width, height) : []
      readonly property var rects: {
        var map = ({})
        for (var i = 0; i < layout.length; i++) map[layout[i].address] = layout[i]
        return map
      }

      Repeater {
        model: ScriptModel { values: mini.layout.map(function(r) { return r.address }) }

        delegate: Item {
          id: thumb
          required property var modelData
          readonly property var rect: mini.rects[modelData] || null
          readonly property var win: root.windowByAddress(modelData)
          readonly property bool highlighted: root.highlightAddress === modelData || root.highlightAddresses.indexOf(modelData) !== -1 || thumbMouse.containsMouse
          readonly property real inset: Style.space(2)

          x: rect ? rect.x + inset : 0
          y: rect ? rect.y + inset : 0
          width: rect ? Math.max(2, rect.width - inset * 2) : 0
          height: rect ? Math.max(2, rect.height - inset * 2) : 0
          // Keep the selected app above other thumbnails crossed on the way
          // in, with one member of a group as the top hit target.
          z: rect && rect.floating ? (root.highlightAddress === modelData ? 4
            : root.highlightAddresses.indexOf(modelData) !== -1 ? 3 : thumbMouse.containsMouse ? 2 : 1) : 0
          opacity: thumb.win && thumb.win.minimized ? 0.4 : 1
          Behavior on opacity { enabled: root.fastDur > 0; NumberAnimation { duration: root.fastDur } }

          Behavior on x { enabled: root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }
          Behavior on y { enabled: root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }
          Behavior on width { enabled: root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }
          Behavior on height { enabled: root.dur > 0; NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }

          ScreencopyView {
            id: capture
            anchors.fill: parent
            captureSource: thumb.win ? thumb.win.toplevel : null
            live: root.cfg.previewLive
            constraintSize: Qt.size(Math.round(thumb.width * 2), Math.round(thumb.height * 2))
            opacity: hasContent ? 1 : 0
            Behavior on opacity { enabled: root.fastDur > 0; NumberAnimation { duration: root.fastDur } }
          }

          // Placeholder until the first frame arrives.
          Rectangle {
            anchors.fill: parent
            visible: !capture.hasContent
            color: Util.alpha(root.fgPopup, 0.08)
          }

          Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: thumb.highlighted ? 2 : 1
            border.color: thumb.highlighted ? Commons.Color.accent : Util.alpha(root.fgPopup, 0.18)
            Behavior on border.color { enabled: root.fastDur > 0; ColorAnimation { duration: root.fastDur } }
          }

          // App badge in the corner, so small thumbnails stay identifiable.
          Rectangle {
            readonly property var info: thumb.win ? root.appInfo(thumb.win.appId, thumb.win.title) : null
            visible: info !== null && thumb.width > 28 && thumb.height > 22
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: Style.space(4)
            width: Style.space(20)
            height: width
            radius: Style.cornerRadius > 0 ? Style.space(5) : 0
            color: Util.alpha(root.bgPopup, 0.85)

            Image {
              anchors.centerIn: parent
              width: Style.space(14)
              height: width
              source: parent.info ? parent.info.source : ""
              sourceSize.width: width * 2
              sourceSize.height: height * 2
              fillMode: Image.PreserveAspectFit
              asynchronous: true
            }
          }

          MouseArea {
            id: thumbMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: {
              if (!containsMouse) {
                if (root.handoffCandidate === thumb.modelData) {
                  root.handoffCandidate = ""
                  handoffTimer.stop()
                }
              } else if (root.previewHandoffPending && root.highlightAddresses.indexOf(thumb.modelData) === -1) {
                root.handoffCandidate = thumb.modelData
                handoffTimer.restart()
              } else {
                root.selectThumbnail(thumb.modelData)
              }
            }
            onClicked: {
              root.focusWindow(thumb.modelData)
              root.hidePreview()
            }
          }
        }
      }
    }
  }

  // Previews → Preview style → Windows: one card per window with its title,
  // in place of the miniature. A hovered app icon narrows it to that app.
  Component {
    id: cardsComponent

    Item {
      id: cards
      readonly property real labelHeight: cardFont.height + Style.space(6)
      readonly property var layout: preview.workspace
        ? Model.windowCards(preview.workspace.windows,
          root.highlightWorkspaceId === root.previewWorkspaceId ? root.highlightAddresses : [],
          width, height, labelHeight) : []
      readonly property var rects: {
        var map = ({})
        for (var i = 0; i < layout.length; i++) map[layout[i].address] = layout[i]
        return map
      }

      FontMetrics {
        id: cardFont
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
      }

      Repeater {
        model: ScriptModel { values: cards.layout.map(function(r) { return r.address }) }

        delegate: Item {
          id: card
          required property var modelData
          readonly property var rect: cards.rects[modelData] || null
          readonly property var win: root.windowByAddress(modelData)
          readonly property var info: win ? root.appInfo(win.appId, win.title) : null
          readonly property bool highlighted: root.highlightAddress === modelData || cardMouse.containsMouse

          x: rect ? rect.x : 0
          y: rect ? rect.y : 0
          width: rect ? rect.width : 0
          height: rect ? rect.height : 0
          opacity: card.win && card.win.minimized ? 0.4 : 1
          Behavior on opacity { enabled: root.fastDur > 0; NumberAnimation { duration: root.fastDur } }

          Item {
            id: shot
            x: card.rect ? card.rect.thumb.x : 0
            y: card.rect ? card.rect.thumb.y : 0
            width: card.rect ? Math.max(2, card.rect.thumb.width) : 0
            height: card.rect ? Math.max(2, card.rect.thumb.height) : 0

            ScreencopyView {
              id: cardCapture
              anchors.fill: parent
              captureSource: card.win ? card.win.toplevel : null
              live: root.cfg.previewLive
              constraintSize: Qt.size(Math.round(shot.width * 2), Math.round(shot.height * 2))
              opacity: hasContent ? 1 : 0
              Behavior on opacity { enabled: root.fastDur > 0; NumberAnimation { duration: root.fastDur } }
            }

            // Placeholder until the first frame arrives.
            Rectangle {
              anchors.fill: parent
              visible: !cardCapture.hasContent
              color: Util.alpha(root.fgPopup, 0.08)
            }

            Rectangle {
              anchors.fill: parent
              color: "transparent"
              border.width: card.highlighted ? 2 : 1
              border.color: card.highlighted ? Commons.Color.accent : Util.alpha(root.fgPopup, 0.18)
              Behavior on border.color { enabled: root.fastDur > 0; ColorAnimation { duration: root.fastDur } }
            }
          }

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: shot.y + shot.height + Style.space(4)
            width: Math.min(implicitWidth, card.width)
            spacing: Style.space(4)

            Image {
              id: cardIcon
              anchors.verticalCenter: parent.verticalCenter
              width: cardFont.height
              height: width
              source: card.info ? card.info.source : ""
              sourceSize.width: width * 2
              sourceSize.height: height * 2
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              visible: status === Image.Ready
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              width: Math.min(implicitWidth, card.width - (cardIcon.visible ? cardIcon.width + parent.spacing : 0))
              text: card.win ? (card.win.title || (card.info ? card.info.name : "")) : ""
              textFormat: Text.PlainText
              color: root.fgPopup
              opacity: card.highlighted ? 1 : 0.75
              elide: Text.ElideRight
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
          }

          MouseArea {
            id: cardMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: if (containsMouse) root.selectThumbnail(card.modelData)
            onClicked: {
              root.focusWindow(card.modelData)
              root.hidePreview()
            }
          }
        }
      }
    }
  }

  // ------------------------------------------------------------ settings panel

  KeyboardPanel {
    id: panel
    anchorItem: root
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: settingsForm
    contentWidth: panel.fittedContentWidth(Style.space(680))
    contentHeight: panel.fittedContentHeight(Math.max(Style.space(520), settingsForm.implicitHeight))

    SpacesSettings {
      id: settingsForm
      anchors.fill: parent
      cfg: root.cfg
      bar: root.bar
      fg: root.fgPopup
      fontFamily: root.fontFamily
      onSettingChanged: function(delta) { root.applySetting(delta) }
      onResetRequested: root.resetSettings()
      onCloseRequested: root.close()
      Connections {
        target: root
        function onOpenedChanged() { settingsForm.confirmingReset = false }
      }
    }
  }
}
