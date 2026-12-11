import QtQuick
import Quickshell
import Quickshell.Io
import "Model.js" as Model

// Event-driven Vortex backend controller for the Omarchy shell bar plugin.
// - Never runs shell interpolation on untrusted data (strict argv arrays).
// - Idle polling only runs lightweight `vortex status --json` at the user's
//   configured interval; live throughput, node list, and routes fetch only
//   while the panel is open.
Item {
  id: root

  property var settings: ({})
  property bool panelOpen: false
  // Optional preview fixture ("connected", "disconnected", "shield", "uninstalled")
  property string demoState: ""

  property bool installed: true
  property bool guiInstalled: false
  property bool daemonOnline: false
  property bool connected: false
  property int _desiredConnected: -1
  readonly property bool active: _desiredConnected === -1 ? connected : (_desiredConnected === 1)

  property string activeId: ""
  property string nodeName: ""
  property string nodeFlag: "🌐"
  property string protocol: ""
  property string server: ""
  property string mode: "tunnel"
  property string _desiredMode: ""
  readonly property string effectiveMode: _desiredMode !== "" ? _desiredMode : mode

  property bool shield: false
  property int _desiredShield: -1
  readonly property bool effectiveShield: _desiredShield === -1 ? shield : (_desiredShield === 1)

  property int uptimeSecs: 0
  property string exitIp: ""
  property string iface: ""
  property string backend: ""
  property string singboxVersion: ""
  property string xrayVersion: ""
  property string selectionMode: "Manual"

  // Live throughput & RTT telemetry
  property double rxBps: 0
  property double txBps: 0
  property double rxTotal: 0
  property double txTotal: 0
  property var rxHistory: []
  property var txHistory: []
  property int currentRttMs: -1

  property var profiles: []
  property bool profilesLoaded: false
  property var rttMap: ({})
  property var presets: ({
    bypass_lan: true,
    block_ads: false,
    direct_domestic: false,
    proxy_all: false,
    tls_fragment: false,
    ipv6: false,
    fake_dns: false
  })
  property int ruleCount: 0
  property var leakReport: null

  property string feedbackMessage: ""
  property bool feedbackError: false
  property bool probing: false
  property bool leaking: false
  property bool actionBusy: false

  readonly property bool busy: actionBusy || probing || leaking || actionProcess.running || importProcess.running
  readonly property int refreshIntervalSec: intSetting("refreshIntervalSec", 10, 5, 300)
  readonly property bool notifyStateChanges: setting("notifyStateChanges", false) === true

  // Internal change signatures & rate-delta tracking
  property string _profilesSig: ""
  property string _routesSig: ""
  property double _lastRxBytes: -1
  property double _lastTxBytes: -1
  property double _lastSampleMs: 0
  property string _pendingActionTag: ""
  property string _pendingImportPayload: ""
  property bool _checkedBinaries: false

  function setting(name, fallback) {
    var v = settings ? settings[name] : undefined
    return v === undefined || v === null ? fallback : v
  }

  function intSetting(name, fallback, minVal, maxVal) {
    var n = parseInt(String(setting(name, fallback)), 10)
    if (!isFinite(n)) n = fallback
    return Math.max(minVal, Math.min(maxVal, n))
  }

  function statusSummaryText() {
    if (!installed) return "not-installed"
    if (!active) return "disconnected (" + effectiveMode + ")"
    return "connected: " + (nodeName || "node") + " (" + effectiveMode + (effectiveShield ? ", shield" : "") + ")"
  }

  function showFeedback(msg, isError) {
    feedbackMessage = Model.clampText(msg, 180)
    feedbackError = Boolean(isError)
    feedbackTimer.restart()
    if (notifyStateChanges && feedbackMessage !== "") {
      Quickshell.execDetached([
        "omarchy-notification-send",
        "Vortex",
        Model.escapeMarkup(feedbackMessage)
      ])
    }
  }

  function applyDemoFixture() {
    if (demoState === "") return
    var d = Model.buildDemoFixture(demoState)
    installed = d.installed
    guiInstalled = d.installed
    daemonOnline = d.daemonOnline
    connected = d.connected
    _desiredConnected = -1
    activeId = d.activeId
    nodeName = d.node
    nodeFlag = d.flag
    protocol = d.protocol
    server = d.server
    mode = d.mode
    _desiredMode = ""
    shield = d.shield
    _desiredShield = -1
    uptimeSecs = d.uptimeSecs
    exitIp = d.exitIp
    iface = d.iface
    backend = d.backend
    singboxVersion = d.singboxVersion
    xrayVersion = d.xrayVersion
    selectionMode = d.selectionMode
    rxBps = d.rxBps
    txBps = d.txBps
    rxTotal = d.rxTotal
    txTotal = d.txTotal
    rxHistory = d.rxHistory
    txHistory = d.txHistory
    currentRttMs = d.currentRttMs
    profiles = d.profiles
    profilesLoaded = true
    presets = d.presets
    ruleCount = d.ruleCount
    leakReport = d.leakReport
  }

  onDemoStateChanged: {
    if (demoState !== "") applyDemoFixture()
    else refreshAll()
  }

  onPanelOpenChanged: {
    if (demoState !== "") return
    if (panelOpen) {
      refreshAll()
    }
  }

  Component.onCompleted: {
    if (demoState !== "") {
      applyDemoFixture()
      return
    }
    checkBinaries()
  }

  function checkBinaries() {
    if (demoState !== "") return
    if (!whichProcess.running) {
      whichProcess.command = ["which", "vortex"]
      whichProcess.running = true
    }
    if (!whichGuiProcess.running) {
      whichGuiProcess.command = ["which", "vortex-gui"]
      whichGuiProcess.running = true
    }
  }

  function refreshStatus() {
    if (demoState !== "") return
    if (!installed) {
      if (!_checkedBinaries) checkBinaries()
      return
    }
    if (statusProcess.running) return
    statusProcess.command = ["vortex", "status", "--json"]
    statusProcess.running = true
    pollWatchdog.restart()
  }

  function refreshProfiles() {
    if (demoState !== "" || !installed || profilesProcess.running) return
    profilesProcess.command = ["vortex", "list", "--json"]
    profilesProcess.running = true
    pollWatchdog.restart()
  }

  function refreshRoutes() {
    if (demoState !== "" || !installed || routesProcess.running) return
    routesProcess.command = ["vortex", "route", "list", "--json"]
    routesProcess.running = true
    pollWatchdog.restart()
  }

  function refreshAll() {
    if (demoState !== "") return
    if (!installed) {
      checkBinaries()
      return
    }
    refreshStatus()
    refreshProfiles()
    refreshRoutes()
  }

  function runVortexAction(args, tag) {
    if (demoState !== "") {
      showFeedback(tag + " (preview)", false)
      return
    }
    if (!installed) {
      showFeedback("Vortex is not installed", true)
      return
    }
    if (actionProcess.running) return
    _pendingActionTag = tag || ""
    actionBusy = true
    actionProcess.command = ["vortex"].concat(args)
    actionProcess.running = true
    actionWatchdog.restart()
  }

  function toggleConnection() {
    if (demoState !== "") {
      connected = !connected
      return
    }
    if (active) {
      disconnect()
    } else {
      _desiredConnected = 1
      runVortexAction(["up"], "connect")
    }
  }

  function connectProfile(profileId) {
    if (!Model.isSafeId(profileId)) return
    if (demoState !== "") {
      connected = true
      activeId = profileId
      for (var i = 0; i < profiles.length; i++) {
        if (profiles[i].id === profileId) {
          nodeName = profiles[i].name
          nodeFlag = profiles[i].flag
          protocol = profiles[i].kind
          currentRttMs = profiles[i].rttMs
          break
        }
      }
      return
    }
    _desiredConnected = 1
    runVortexAction(["up", profileId], "connect")
  }

  function connectBest() {
    if (demoState !== "") {
      connected = true
      showFeedback("Connected to fastest node", false)
      return
    }
    _desiredConnected = 1
    runVortexAction(["best"], "best")
  }

  function disconnect() {
    if (demoState !== "") {
      connected = false
      rxBps = 0
      txBps = 0
      return
    }
    _desiredConnected = 0
    runVortexAction(["down"], "disconnect")
  }

  function toggleMode() {
    var next = effectiveMode === "tunnel" ? "proxy" : "tunnel"
    if (demoState !== "") {
      mode = next
      return
    }
    _desiredMode = next
    _lastRxBytes = -1
    _lastTxBytes = -1
    _lastSampleMs = 0
    runVortexAction(["mode", next], "mode:" + next)
  }

  function toggleShield() {
    var next = !effectiveShield
    if (demoState !== "") {
      shield = next
      return
    }
    _desiredShield = next ? 1 : 0
    runVortexAction(["shield", next ? "on" : "off"], "shield")
  }

  function togglePreset(key) {
    var allowed = {
      bypass_lan: true,
      block_ads: true,
      direct_domestic: true,
      proxy_all: true,
      tls_fragment: true,
      ipv6: true,
      fake_dns: true
    }
    if (!allowed[key]) return
    var next = !Boolean(presets[key])
    if (demoState !== "") {
      var copy = Object.assign({}, presets)
      copy[key] = next
      presets = copy
      return
    }
    var updated = Object.assign({}, presets)
    updated[key] = next
    presets = updated
    runVortexAction(["route", "preset", key, next ? "on" : "off"], "preset")
  }

  function probeAll() {
    if (demoState !== "") {
      showFeedback("Latency probed across 5 nodes", false)
      return
    }
    if (!installed || pingProcess.running) return
    probing = true
    pingProcess.command = ["vortex", "ping", "--json"]
    pingProcess.running = true
  }

  function runLeakAudit() {
    if (demoState !== "") {
      showFeedback("Leak audit passed", false)
      return
    }
    if (!installed || leakProcess.running) return
    leaking = true
    leakProcess.command = ["vortex", "leaks", "--json"]
    leakProcess.running = true
  }

  function pasteFromClipboard() {
    if (demoState !== "") {
      showFeedback("Clipboard link imported", false)
      return
    }
    if (!installed || pasteProcess.running) return
    pasteProcess.command = ["wl-paste", "--no-newline"]
    pasteProcess.running = true
  }

  function copyExitIp() {
    var ip = Model.clampText(exitIp, 64)
    if (ip === "") return
    Quickshell.execDetached(["wl-copy", "--", ip])
    showFeedback("Copied " + ip, false)
  }

  function refreshSecurity() {
    refreshAll()
    showFeedback("Refreshed Vortex status", false)
  }

  function openGui() {
    if (guiInstalled) {
      Quickshell.execDetached(["vortex-gui"])
    } else {
      openTui()
    }
  }

  function openTui() {
    Quickshell.execDetached(["omarchy-launch-tui", "vortex"])
  }

  function installVortex() {
    Quickshell.execDetached(["xdg-open", "https://github.com/vispobish01-netizen/vortex/releases"])
    showFeedback("Opened Vortex releases page", false)
  }

  function openProjectRepo() {
    Quickshell.execDetached(["xdg-open", "https://github.com/vispobish01-netizen/vortex"])
  }

  function _updateCurrentRtt() {
    if (activeId !== "" && rttMap[activeId] !== undefined && rttMap[activeId] > 0) {
      currentRttMs = rttMap[activeId]
    } else {
      for (var i = 0; i < profiles.length; i++) {
        if (profiles[i].active && profiles[i].rttMs > 0) {
          currentRttMs = profiles[i].rttMs
          return
        }
      }
      currentRttMs = -1
    }
  }

  function _applyStatusParsed(st) {
    if (!st.valid) return
    daemonOnline = st.daemonOnline
    connected = st.connected
    _desiredConnected = -1
    activeId = st.activeId
    nodeName = st.node
    nodeFlag = st.flag
    protocol = st.protocol
    server = st.server
    mode = st.mode
    _desiredMode = ""
    shield = st.shield
    _desiredShield = -1
    uptimeSecs = st.uptimeSecs
    exitIp = st.exitIp
    iface = st.iface
    backend = st.backend
    singboxVersion = st.singboxVersion
    xrayVersion = st.xrayVersion
    selectionMode = st.selectionMode

    var nowMs = Date.now()
    if (st.connected) {
      var hasLiveRate = (st.rxBytesSec > 0 || st.txBytesSec > 0)
      var canComputeDelta = (_lastSampleMs > 0 && _lastRxBytes >= 0 && st.rxBytes >= _lastRxBytes && st.txBytes >= _lastTxBytes)
      if (hasLiveRate) {
        rxBps = st.rxBytesSec
        txBps = st.txBytesSec
        rxTotal = st.rxBytes
        txTotal = st.txBytes
        rxHistory = Model.pushSample(rxHistory, rxBps)
        txHistory = Model.pushSample(txHistory, txBps)
        _lastRxBytes = st.rxBytes
        _lastTxBytes = st.txBytes
        _lastSampleMs = nowMs
      } else if (st.rxBytes > 0 || st.txBytes > 0) {
        rxTotal = st.rxBytes
        txTotal = st.txBytes
        if (canComputeDelta) {
          var dt = Math.max(0.25, (nowMs - _lastSampleMs) / 1000.0)
          rxBps = (st.rxBytes - _lastRxBytes) / dt
          txBps = (st.txBytes - _lastTxBytes) / dt
        } else {
          rxBps = Math.max(0, st.rxBytesSec)
          txBps = Math.max(0, st.txBytesSec)
        }
        rxHistory = Model.pushSample(rxHistory, rxBps)
        txHistory = Model.pushSample(txHistory, txBps)
        _lastRxBytes = st.rxBytes
        _lastTxBytes = st.txBytes
        _lastSampleMs = nowMs
      } else if (st.rxBytesSec >= 0 && st.txBytesSec >= 0) {
        rxBps = st.rxBytesSec
        txBps = st.txBytesSec
        rxTotal = st.rxBytes
        txTotal = st.txBytes
        rxHistory = Model.pushSample(rxHistory, rxBps)
        txHistory = Model.pushSample(txHistory, txBps)
        _lastRxBytes = st.rxBytes
        _lastTxBytes = st.txBytes
        _lastSampleMs = nowMs
      } else if (st.mode === "tunnel" && !sysStatsProcess.running) {
        // Fallback for older vortex CLI binaries: read vx0 sysfs counters directly.
        sysStatsProcess.command = ["cat", "/sys/class/net/vx0/statistics/rx_bytes", "/sys/class/net/vx0/statistics/tx_bytes"]
        sysStatsProcess.running = true
      }
    } else {
      rxBps = 0
      txBps = 0
      rxTotal = 0
      txTotal = 0
      rxHistory = []
      txHistory = []
      _lastRxBytes = -1
      _lastTxBytes = -1
      _lastSampleMs = 0
    }
    _updateCurrentRtt()
  }

  // Idle timer: lightweight bar check (faster only while connected with live speed bar label)
  Timer {
    id: idleTimer
    interval: (root.connected && String(root.setting("barLabelMode", "flag_rtt")) === "speed")
      ? Math.min(root.refreshIntervalSec * 1000, 2500)
      : (root.refreshIntervalSec * 1000)
    repeat: true
    running: root.demoState === "" && root.installed && !root.panelOpen
    onTriggered: root.refreshStatus()
  }

  // Live timer: smooth throughput/uptime updates ONLY while the panel is open
  Timer {
    id: liveTimer
    interval: 1500
    repeat: true
    running: root.demoState === "" && root.installed && root.panelOpen
    onTriggered: root.refreshStatus()
  }

  Timer {
    id: delayedRefresh
    interval: 550
    repeat: false
    onTriggered: root.refreshAll()
  }

  Timer {
    id: feedbackTimer
    interval: 3800
    repeat: false
    onTriggered: root.feedbackMessage = ""
  }

  Timer {
    id: pollWatchdog
    interval: 12000
    repeat: false
    onTriggered: {
      if (statusProcess.running) statusProcess.running = false
      if (profilesProcess.running) profilesProcess.running = false
      if (routesProcess.running) routesProcess.running = false
    }
  }

  Timer {
    id: actionWatchdog
    interval: 25000
    repeat: false
    onTriggered: {
      if (actionProcess.running) {
        actionProcess.running = false
        root.actionBusy = false
        root._desiredConnected = -1
        root._desiredMode = ""
        root._desiredShield = -1
        root.showFeedback("Action timed out", true)
      }
    }
  }

  Process {
    id: whichProcess
    running: false
    command: []
    onExited: function(exitCode) {
      if (root.demoState !== "") return
      root._checkedBinaries = true
      root.installed = (exitCode === 0)
      if (root.installed) {
        root.refreshStatus()
        if (root.panelOpen) {
          root.refreshProfiles()
          root.refreshRoutes()
        }
      }
    }
  }

  Process {
    id: whichGuiProcess
    running: false
    command: []
    onExited: function(exitCode) {
      root.guiInstalled = (exitCode === 0)
    }
  }

  Process {
    id: statusProcess
    running: false
    command: []
    stdout: StdioCollector { id: statusOut; waitForEnd: true }
    onExited: function(exitCode) {
      if (root.demoState !== "") return
      if (exitCode === 0) {
        root._applyStatusParsed(Model.parseStatus(String(statusOut.text || "")))
      }
    }
  }

  Process {
    id: sysStatsProcess
    running: false
    command: []
    stdout: StdioCollector { id: sysStatsOut; waitForEnd: true }
    onExited: function(exitCode) {
      if (root.demoState !== "" || exitCode !== 0 || !root.connected) return
      var lines = String(sysStatsOut.text || "").trim().split(/\s+/)
      if (lines.length < 2) return
      var rx = Math.max(0, Number(lines[0]) || 0)
      var tx = Math.max(0, Number(lines[1]) || 0)
      var nowMs = Date.now()
      root.rxTotal = rx
      root.txTotal = tx
      if (root._lastSampleMs > 0 && root._lastRxBytes >= 0 && rx >= root._lastRxBytes && tx >= root._lastTxBytes) {
        var dt = Math.max(0.25, (nowMs - root._lastSampleMs) / 1000.0)
        root.rxBps = (rx - root._lastRxBytes) / dt
        root.txBps = (tx - root._lastTxBytes) / dt
        root.rxHistory = Model.pushSample(root.rxHistory, root.rxBps)
        root.txHistory = Model.pushSample(root.txHistory, root.txBps)
      }
      root._lastRxBytes = rx
      root._lastTxBytes = tx
      root._lastSampleMs = nowMs
    }
  }

  Process {
    id: profilesProcess
    running: false
    command: []
    stdout: StdioCollector { id: profilesOut; waitForEnd: true }
    onExited: function(exitCode) {
      root.profilesLoaded = true
      if (exitCode !== 0) return
      var next = Model.parseProfiles(String(profilesOut.text || ""), root.rttMap, root.activeId, root.nodeName)
      var sig = JSON.stringify(next)
      if (sig !== root._profilesSig) {
        root._profilesSig = sig
        root.profiles = next
      }
      root._updateCurrentRtt()
    }
  }

  Process {
    id: routesProcess
    running: false
    command: []
    stdout: StdioCollector { id: routesOut; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode !== 0) return
      var parsed = Model.parseRoutes(String(routesOut.text || ""))
      var sig = JSON.stringify(parsed)
      if (sig !== root._routesSig) {
        root._routesSig = sig
        root.presets = parsed.presets
        root.ruleCount = parsed.ruleCount
      }
    }
  }

  Process {
    id: actionProcess
    running: false
    command: []
    stdout: StdioCollector { id: actionOut; waitForEnd: true }
    stderr: StdioCollector { id: actionErr; waitForEnd: true }
    onExited: function(exitCode) {
      actionWatchdog.stop()
      root.actionBusy = false
      if (exitCode !== 0) {
        root._desiredConnected = -1
        root._desiredMode = ""
        root._desiredShield = -1
        var errText = String(actionErr.text || actionOut.text || "").trim()
        var lastLine = errText.split("\n").filter(function(l) { return l.trim() !== "" }).pop() || "Action failed"
        root.showFeedback(lastLine.replace(/\x1b\[[0-9;]*m/g, ""), true)
      } else {
        if (root._pendingActionTag === "import") {
          root.showFeedback("Imported payload from clipboard", false)
        } else if (root._pendingActionTag === "best") {
          root.showFeedback("Connected to fastest node", false)
        } else if (root._pendingActionTag === "mode:tunnel") {
          root.showFeedback("Switched to TUN (vx0)", false)
        } else if (root._pendingActionTag === "mode:proxy") {
          root.showFeedback("Switched to Proxy (127.0.0.1:1080)", false)
        }
      }
      delayedRefresh.restart()
    }
  }

  Process {
    id: pingProcess
    running: false
    command: []
    stdout: StdioCollector { id: pingOut; waitForEnd: true }
    onExited: function(exitCode) {
      root.probing = false
      if (exitCode !== 0) {
        root.showFeedback("Latency probe failed", true)
        return
      }
      root.rttMap = Model.parsePingResults(String(pingOut.text || ""))
      root._profilesSig = ""
      root.refreshProfiles()
      root.showFeedback("Latency updated", false)
    }
  }

  Process {
    id: leakProcess
    running: false
    command: []
    stdout: StdioCollector { id: leakOut; waitForEnd: true }
    onExited: function(exitCode) {
      root.leaking = false
      var rep = Model.parseLeakReport(String(leakOut.text || ""))
      if (exitCode !== 0) {
        if (rep && rep.isSecure === false) {
          root.leakReport = rep
          root.showFeedback("Potential leak detected", true)
        } else {
          root.leakReport = null
          root.showFeedback("Leak audit failed (exit " + exitCode + ")", true)
        }
        return
      }
      if (!rep) {
        root.leakReport = null
        root.showFeedback("Leak audit returned incomplete data", true)
        return
      }
      root.leakReport = rep
      root.showFeedback(rep.isSecure ? "Zero leaks detected" : "Potential leak detected", !rep.isSecure)
    }
  }

  Process {
    id: pasteProcess
    running: false
    command: []
    stdout: StdioCollector { id: pasteOut; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.showFeedback("Clipboard is empty", true)
        return
      }
      var payload = String(pasteOut.text || "").trim()
      if (payload === "" || payload.length > 32768) {
        root.showFeedback("Clipboard empty or too large", true)
        return
      }
      if (importProcess.running) return
      // Pass payload over private stdin (never argv) so credentials never appear in process arguments.
      root._pendingImportPayload = payload
      root.actionBusy = true
      importProcess.stdinEnabled = true
      importProcess.command = ["vortex", "add", "-"]
      importProcess.running = true
    }
  }

  Process {
    id: importProcess
    running: false
    stdinEnabled: true
    command: []
    stdout: StdioCollector { id: importOut; waitForEnd: true }
    stderr: StdioCollector { id: importErr; waitForEnd: true }
    onRunningChanged: {
      if (running && root._pendingImportPayload !== "") {
        var data = root._pendingImportPayload
        root._pendingImportPayload = ""
        importProcess.write(data + "\n")
        importProcess.stdinEnabled = false
      }
    }
    onExited: function(exitCode) {
      root.actionBusy = false
      root._pendingImportPayload = ""
      if (exitCode !== 0) {
        var errText = String(importErr.text || importOut.text || "").trim()
        var lastLine = errText.split("\n").filter(function(l) { return l.trim() !== "" }).pop() || "Import failed"
        root.showFeedback(lastLine.replace(/\x1b\[[0-9;]*m/g, ""), true)
      } else {
        root.showFeedback("Imported payload from clipboard", false)
      }
      delayedRefresh.restart()
    }
  }
}
