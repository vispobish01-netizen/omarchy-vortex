import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import qs.Ui as Ui
import "Model.js" as Model

// Vortex — Native Omarchy bar widget & keyboard-driven VPN/Proxy control center.
// Built on Omarchy's official Ui.Panel + BarIconButton + KeyboardPanel kit so
// themes, corner radius, motion, animations toggle, and RTL mirroring work live.
Ui.Panel {
  id: root
  moduleName: "vispobish.vortex"
  ipcTarget: "vispobish.vortex"
  manageIpc: false

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Optional preview/testing property for `omarchy agent look plugin --set demoState=...`
  property string demoState: ""
  readonly property alias panelContentComponent: panel.content

  // Settings persisted in shell.json via manifest schema
  readonly property bool showBarLabel: setting("showBarLabel", true) !== false
  readonly property string barLabelMode: String(setting("barLabelMode", "flag_rtt"))
  readonly property bool showSparkline: setting("showSparkline", true) !== false

  // Live theme tokens
  readonly property bool vertical: bar ? bar.vertical : false
  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color urgent: bar ? bar.urgent : Commons.Color.urgent
  readonly property color accent: Commons.Color.accent
  readonly property color dim: Qt.darker(foreground, 1.48)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  // Navigation & tab state
  property string activeTab: "nodes" // "nodes" | "routing" | "security"
  property string searchQuery: ""
  property int nodeCursor: 0
  property bool cursorActive: false

  readonly property var filteredProfiles: Model.filterProfiles(vortex.profiles, searchQuery)

  readonly property string computedBarLabel: {
    if (vertical || !showBarLabel || !vortex.installed || !vortex.active) return ""
    if (barLabelMode === "speed" && vortex.rxBps > 0) {
      return Model.formatCompactRate(vortex.rxBps)
    }
    if (barLabelMode === "node") {
      return Model.clampText(vortex.nodeFlag + " " + Model.stripLeadingFlag(vortex.nodeName), 14)
    }
    if (barLabelMode === "rtt") {
      return vortex.currentRttMs > 0 ? (Commons.I18n.formatNumber(vortex.currentRttMs) + "ms") : vortex.effectiveMode.toUpperCase()
    }
    // Default "flag_rtt": crisp flag + live latency (or protocol if latency not yet probed)
    if (vortex.currentRttMs > 0) {
      return vortex.nodeFlag + " " + Commons.I18n.formatNumber(vortex.currentRttMs) + "ms"
    }
    return vortex.nodeFlag + (vortex.protocol !== "" ? (" " + vortex.protocol) : "")
  }

  readonly property string safeTooltip: {
    if (!vortex.installed) {
      return Model.escapeMarkup(strings.t("tooltip.notInstalled"))
    }
    if (!vortex.active) {
      return Model.escapeMarkup(strings.t("tooltip.disconnected").arg(vortex.effectiveMode.toUpperCase()))
    }
    var shieldStr = vortex.effectiveShield ? strings.t("state.armed") : strings.t("state.off")
    return Model.escapeMarkup(
      strings.t("tooltip.connected")
        .arg(vortex.nodeName || "Vortex")
        .arg(vortex.effectiveMode.toUpperCase())
        .arg(shieldStr)
    )
  }

  function clampNodeCursor() {
    if (filteredProfiles.length === 0) nodeCursor = 0
    else nodeCursor = Math.max(0, Math.min(nodeCursor, filteredProfiles.length - 1))
  }

  function moveNodeCursor(delta) {
    if (filteredProfiles.length === 0) return
    cursorActive = true
    nodeCursor = Math.max(0, Math.min(filteredProfiles.length - 1, nodeCursor + delta))
  }

  function activateCurrentNode() {
    if (activeTab !== "nodes" || filteredProfiles.length === 0) return
    clampNodeCursor()
    var p = filteredProfiles[nodeCursor]
    if (p) vortex.connectProfile(p.id)
  }

  onFilteredProfilesChanged: clampNodeCursor()

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Service {
    id: vortex
    settings: root.settings
    panelOpen: root.opened
    demoState: root.demoState
  }

  ShellIpc {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function connect(): string { vortex.toggleConnection(); return "ok" }
    function disconnect(): string { vortex.disconnect(); return "ok" }
    function toggleVortex(): string { vortex.toggleConnection(); return "ok" }
    function best(): string { vortex.connectBest(); return "ok" }
    function toggleShield(): string { vortex.toggleShield(); return "ok" }
    function toggleMode(): string { vortex.toggleMode(); return "ok" }
    function refresh(): string { vortex.refreshAll(); return "ok" }
    function status(): string { return vortex.statusSummaryText() }
  }

  // ─────────────────── Bar Button ───────────────────
  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    labelText: root.computedBarLabel
    tooltipText: root.safeTooltip
    iconComponent: Component {
      Item {
        VortexIcon {
          x: (parent.width - width) / 2
          y: (parent.height - height) / 2
          iconSize: button.iconSize
          color: vortex.active ? root.barForeground : Qt.darker(root.barForeground, 1.55)
          accentColor: root.accent
          badgeColor: root.urgent
          connected: vortex.active
          shielded: vortex.effectiveShield
          busy: vortex.busy
          warning: !vortex.installed
        }
      }
    }
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) vortex.toggleConnection()
      else if (mouseButton === Qt.MiddleButton) vortex.toggleShield()
      else root.toggle()
    }
  }

  // ─────────────────── Keyboard-Driven Panel ───────────────────
  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(404))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(600))

    content: PanelKeyCatcher {
      id: keyCatcher
      property alias searchField: searchField

      implicitHeight: mainColumn.implicitHeight
      anchors.fill: parent
      blocked: searchField.activeFocus

      onMoveRequested: function(dx, dy) {
        if (dy !== 0 && root.activeTab === "nodes") {
          root.moveNodeCursor(dy)
        }
      }
      onActivateRequested: {
        if (root.activeTab === "nodes" && root.cursorActive) root.activateCurrentNode()
        else vortex.toggleConnection()
      }
      onCloseRequested: {
        if (root.searchQuery !== "") root.searchQuery = ""
        else root.close()
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "/") {
          root.activeTab = "nodes"
          searchField.forceActiveFocus()
        } else if (t === "1") {
          root.activeTab = "nodes"
        } else if (t === "2") {
          root.activeTab = "routing"
        } else if (t === "3") {
          root.activeTab = "security"
        } else if (t === "t" || t === "T") {
          vortex.toggleConnection()
        } else if (t === "b" || t === "B") {
          vortex.connectBest()
        } else if (t === "m" || t === "M") {
          vortex.toggleMode()
        } else if (t === "k" || t === "K") {
          vortex.toggleShield()
        } else if (t === "p" || t === "P") {
          vortex.probeAll()
        } else if (t === "v" || t === "V") {
          vortex.pasteFromClipboard()
        } else if (t === "g" || t === "G") {
          vortex.openGui()
        } else if (t === "r" || t === "R") {
          vortex.refreshAll()
        }
      }

      Column {
        id: mainColumn
        width: parent.width
        spacing: Style.space(10)

        // ═══════ 1. Hero Header ═══════
        PanelHero {
          id: hero
          width: parent.width
          title: !vortex.installed
            ? "Vortex"
            : (vortex.active ? (vortex.nodeFlag + " " + Model.stripLeadingFlag(vortex.nodeName || "Vortex")) : "Vortex")
          meta: {
            if (!vortex.installed) return strings.t("hero.notInstalledMeta")
            if (!vortex.active) return strings.t("hero.standbyMeta").arg(vortex.effectiveMode.toUpperCase())
            var parts = [vortex.effectiveMode.toUpperCase()]
            if (vortex.backend !== "") parts.push(vortex.backend.toUpperCase())
            if (vortex.uptimeSecs > 0) parts.push(Model.formatUptime(vortex.uptimeSecs))
            return parts.join(" · ")
          }
          detail: vortex.active && vortex.protocol !== "" ? vortex.protocol : ""
          foreground: root.foreground
          fontFamily: root.fontFamily
          iconOpacity: vortex.active ? 1.0 : 0.6
          iconComponent: Component {
            VortexIcon {
              iconSize: Style.font.display
              color: vortex.active ? root.foreground : root.dim
              accentColor: root.accent
              badgeColor: root.urgent
              connected: vortex.active
              shielded: vortex.effectiveShield
              busy: vortex.busy
              warning: !vortex.installed
            }
          }
          trailingControl: Component {
            ToggleSwitch {
              id: powerSwitch
              visible: vortex.installed
              checked: vortex.active
              busy: vortex.actionBusy
              foreground: hero.foreground
              accent: root.accent
              onToggled: vortex.toggleConnection()
              PanelToolTip {
                visible: powerSwitch.containsMouse
                text: Model.escapeMarkup(vortex.active ? strings.t("action.disconnect") : strings.t("action.connect"))
                fontFamily: hero.fontFamily
              }
            }
          }
        }

        // ═══════ Onboarding Card (when Vortex is not yet installed) ═══════
        BorderSurface {
          visible: !vortex.installed
          width: parent.width
          implicitHeight: onboardCol.implicitHeight + Style.space(20)
          radius: Style.cornerRadius
          color: Style.normalFillFor(root.foreground, root.accent)
          borderSpec: Border.controlSpec("normal", root.foreground, root.accent)

          Column {
            id: onboardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(10)
            spacing: Style.space(8)

            PlainText {
              width: parent.width
              text: strings.t("onboarding.title")
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.subtitle
              font.bold: true
              wrapMode: Text.WordWrap
            }

            PlainText {
              width: parent.width
              text: strings.t("onboarding.body")
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }

            Row {
              width: parent.width
              spacing: Style.space(8)

              Button {
                width: Math.floor((parent.width - Style.space(8)) * 0.62)
                text: strings.t("onboarding.install")
                iconText: "󰉁"
                selected: true
                bordered: true
                foreground: root.foreground
                accent: root.accent
                fontFamily: root.fontFamily
                onClicked: {
                  vortex.installVortex()
                  root.close()
                }
              }

              Button {
                width: Math.floor((parent.width - Style.space(8)) * 0.38)
                text: "GitHub"
                iconText: "󰏌"
                bordered: true
                foreground: root.foreground
                accent: root.accent
                fontFamily: root.fontFamily
                onClicked: vortex.openProjectRepo()
              }
            }
          }
        }

        // ═══════ Inline Toast Feedback ═══════
        BorderSurface {
          visible: vortex.feedbackMessage !== ""
          width: parent.width
          implicitHeight: fbText.implicitHeight + Style.space(10)
          radius: Style.cornerRadius
          color: Qt.alpha(vortex.feedbackError ? root.urgent : root.accent, 0.14)
          borderSpec: Border.controlSpec("normal", vortex.feedbackError ? root.urgent : root.accent, root.accent)

          PlainText {
            id: fbText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Style.space(10)
            anchors.rightMargin: Style.space(10)
            text: vortex.feedbackMessage
            color: vortex.feedbackError ? root.urgent : root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
            wrapMode: Text.WordWrap
          }
        }

        // ═══════ 2. Live Telemetry & Throughput Sparkline (when connected) ═══════
        BorderSurface {
          visible: vortex.installed && vortex.active
          width: parent.width
          implicitHeight: telemetryCol.implicitHeight + Style.space(16)
          radius: Style.cornerRadius
          color: Style.normalFillFor(root.foreground, root.accent)
          borderSpec: Border.controlSpec("normal", root.foreground, root.accent)

          opacity: visible ? 1 : 0
          scale: visible ? 1 : 0.97
          Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
          Behavior on scale { NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

          Column {
            id: telemetryCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(8)
            spacing: Style.space(6)

            RowLayout {
              width: parent.width
              spacing: Style.space(8)

              // Download
              Column {
                Layout.fillWidth: true
                spacing: 1
                PlainText {
                  text: strings.t("telemetry.download")
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Math.max(9, Style.font.caption - 1)
                }
                PlainText {
                  text: "󰁅 " + Model.formatRate(vortex.rxBps)
                  color: root.accent
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }
              }

              // Upload
              Column {
                Layout.fillWidth: true
                spacing: 1
                PlainText {
                  text: strings.t("telemetry.upload")
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Math.max(9, Style.font.caption - 1)
                }
                PlainText {
                  text: "󰁝 " + Model.formatRate(vortex.txBps)
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }
              }

              // RTT / Exit IP
              Column {
                Layout.alignment: Qt.AlignRight
                spacing: 1
                PlainText {
                  anchors.right: parent.right
                  text: vortex.exitIp !== "" ? vortex.exitIp : (vortex.iface || "127.0.0.1:1080")
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Math.max(9, Style.font.caption - 1)
                }
                PlainText {
                  anchors.right: parent.right
                  text: vortex.currentRttMs > 0
                    ? (Commons.I18n.formatNumber(vortex.currentRttMs) + " ms")
                    : Model.formatBytes(vortex.rxTotal + vortex.txTotal)
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }
              }

              PanelActionButton {
                visible: vortex.exitIp !== ""
                iconText: "󰆏"
                tooltipText: Model.escapeMarkup(strings.t("action.copyExitIp"))
                foreground: root.foreground
                fontFamily: root.fontFamily
                onClicked: vortex.copyExitIp()
              }
            }

            Sparkline {
              visible: root.showSparkline && vortex.rxHistory.length >= 2
              width: parent.width
              rxSeries: vortex.rxHistory
              txSeries: vortex.txHistory
              primaryColor: root.accent
              secondaryColor: root.foreground
              gridColor: Qt.alpha(root.foreground, 0.12)
              labelColor: root.dim
              fontFamily: root.fontFamily
              peakLabel: {
                var maxR = 0
                for (var i = 0; i < vortex.rxHistory.length; i++) {
                  if (vortex.rxHistory[i] > maxR) maxR = vortex.rxHistory[i]
                }
                return maxR > 0 ? Model.formatRate(maxR) : ""
              }
            }
          }
        }

        // ═══════ 3. Quick Control Strip ═══════
        RowLayout {
          visible: vortex.installed
          width: parent.width
          spacing: Style.space(6)

          Button {
            Layout.fillWidth: true
            text: vortex.effectiveMode === "tunnel" ? "TUN" : "PROXY"
            iconText: "󰓡"
            selected: vortex.effectiveMode === "tunnel"
            bordered: true
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.caption
            tooltipText: Model.escapeMarkup(strings.t("tooltip.modeToggle"))
            onClicked: vortex.toggleMode()
          }

          Button {
            Layout.fillWidth: true
            text: strings.t("action.shield")
            iconText: vortex.effectiveShield ? "󰕥" : "󰦞"
            selected: vortex.effectiveShield
            bordered: true
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.caption
            tooltipText: Model.escapeMarkup(strings.t("tooltip.shieldToggle"))
            onClicked: vortex.toggleShield()
          }

          Button {
            Layout.fillWidth: true
            text: strings.t("action.fastest")
            iconText: "󰉁"
            bordered: true
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.caption
            tooltipText: Model.escapeMarkup(strings.t("tooltip.fastest"))
            onClicked: vortex.connectBest()
          }

          Button {
            Layout.fillWidth: true
            text: strings.t("action.ping")
            iconText: "󰐷"
            iconSpinning: vortex.probing
            bordered: true
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.caption
            tooltipText: Model.escapeMarkup(strings.t("tooltip.pingAll"))
            onClicked: vortex.probeAll()
          }
        }

        PanelSeparator {
          visible: vortex.installed
          width: parent.width
        }

        // ═══════ 4. Section Tab Bar (Nodes / Routing / Security) ═══════
        RowLayout {
          visible: vortex.installed
          width: parent.width
          spacing: Style.space(6)

          Button {
            Layout.fillWidth: true
            text: strings.t("tab.nodes") + " (" + Commons.I18n.formatNumber(vortex.profiles.length) + ")"
            selected: root.activeTab === "nodes"
            bordered: root.activeTab === "nodes"
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.caption
            onClicked: root.activeTab = "nodes"
          }

          Button {
            Layout.fillWidth: true
            text: strings.t("tab.routing")
            selected: root.activeTab === "routing"
            bordered: root.activeTab === "routing"
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.caption
            onClicked: root.activeTab = "routing"
          }

          Button {
            Layout.fillWidth: true
            text: strings.t("tab.security")
            selected: root.activeTab === "security"
            bordered: root.activeTab === "security"
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.caption
            onClicked: root.activeTab = "security"
          }
        }

        // ═══════ TAB 1: NODES LIST ═══════
        Column {
          visible: vortex.installed && root.activeTab === "nodes"
          width: parent.width
          spacing: Style.space(6)

          // Inline search bar
          BorderSurface {
            width: parent.width
            implicitHeight: Style.space(30)
            radius: Style.cornerRadius
            color: Style.normalFillFor(root.foreground, root.accent)
            borderSpec: Border.controlSpec(searchField.activeFocus ? "focus" : "normal", root.foreground, root.accent)

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: Style.space(8)
              anchors.rightMargin: Style.space(6)
              spacing: Style.space(6)

              PlainText {
                text: "󰍉"
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
              }

              Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                PlainText {
                  anchors.verticalCenter: parent.verticalCenter
                  visible: searchField.text === ""
                  text: strings.t("nodes.searchPlaceholder")
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                }

                FilterInput {
                  id: searchField
                  anchors.fill: parent
                  verticalAlignment: TextInput.AlignVCenter
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  text: root.searchQuery
                  onTextChanged: root.searchQuery = text
                  Keys.onEscapePressed: {
                    if (text !== "") {
                      text = ""
                    } else {
                      keyCatcher.forceActiveFocus()
                    }
                  }
                  Keys.onReturnPressed: {
                    keyCatcher.forceActiveFocus()
                    if (root.filteredProfiles.length > 0) {
                      root.nodeCursor = 0
                      root.cursorActive = true
                      root.activateCurrentNode()
                    }
                  }
                }
              }

              PanelActionButton {
                visible: root.searchQuery !== ""
                iconText: "󰅖"
                size: Style.space(20)
                fontSize: Style.font.caption
                foreground: root.dim
                fontFamily: root.fontFamily
                onClicked: root.searchQuery = ""
              }
            }
          }

          // Virtualized Node Rows
          ListView {
            id: nodesList
            width: parent.width
            height: root.filteredProfiles.length > 0
              ? Math.min(Style.space(220), root.filteredProfiles.length * Style.space(42) + Math.max(0, root.filteredProfiles.length - 1) * Style.space(4))
              : Style.space(52)
            clip: true
            spacing: Style.space(4)
            model: root.filteredProfiles
            boundsBehavior: Flickable.StopAtBounds

            delegate: CursorSurface {
              id: nodeRow
              required property var modelData
              required property int index

              width: ListView.view.width
              height: Style.space(42)
              current: modelData.active
              hasCursor: root.cursorActive && root.nodeCursor === index
              foreground: root.foreground
              accent: root.accent

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Style.space(10)
                anchors.rightMargin: Style.space(10)
                spacing: Style.space(8)

                Rectangle {
                  Layout.preferredWidth: 7
                  Layout.preferredHeight: 7
                  radius: 4
                  color: nodeRow.modelData.active ? root.accent : Qt.alpha(root.foreground, 0.28)
                }

                Column {
                  Layout.fillWidth: true
                  spacing: 1

                  PlainText {
                    width: parent.width
                    text: nodeRow.modelData.flag + " " + nodeRow.modelData.name
                    color: nodeRow.modelData.active ? root.accent : root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    font.bold: nodeRow.modelData.active
                    elide: Text.ElideRight
                  }

                  PlainText {
                    width: parent.width
                    text: nodeRow.modelData.transport + " · " + nodeRow.modelData.security + (nodeRow.modelData.server !== "" ? (" · " + nodeRow.modelData.server) : "")
                    color: root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Math.max(9, Style.font.caption - 1)
                    elide: Text.ElideRight
                  }
                }

                // Protocol Pill
                BorderSurface {
                  implicitWidth: protoLbl.implicitWidth + Style.space(8)
                  implicitHeight: protoLbl.implicitHeight + Style.space(3)
                  radius: Style.cornerRadius
                  color: "transparent"
                  borderSpec: Border.controlSpec("normal", nodeRow.modelData.active ? root.accent : root.foreground, root.accent)

                  PlainText {
                    id: protoLbl
                    anchors.centerIn: parent
                    text: nodeRow.modelData.kind
                    color: nodeRow.modelData.active ? root.accent : root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Math.max(9, Style.font.caption - 1)
                    font.bold: true
                  }
                }

                // RTT
                PlainText {
                  Layout.preferredWidth: Style.space(44)
                  horizontalAlignment: Text.AlignRight
                  text: nodeRow.modelData.rttMs > 0
                    ? (Commons.I18n.formatNumber(nodeRow.modelData.rttMs) + "ms")
                    : (nodeRow.modelData.rttMs === -2 ? "—" : "")
                  color: nodeRow.modelData.rttMs > 0
                    ? (nodeRow.modelData.rttMs < 120 ? root.accent : (nodeRow.modelData.rttMs < 260 ? root.foreground : root.urgent))
                    : root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: nodeRow.modelData.rttMs > 0
                }
              }

              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                  root.cursorActive = true
                  root.nodeCursor = nodeRow.index
                }
                onClicked: vortex.connectProfile(nodeRow.modelData.id)
              }
            }

            PlainText {
              anchors.centerIn: parent
              visible: nodesList.count === 0
              width: parent.width - Style.space(16)
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.WordWrap
              text: vortex.profilesLoaded ? strings.t("nodes.empty") : strings.t("nodes.loading")
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
          }
        }

        // ═══════ TAB 2: ROUTING & SPLIT TUNNELING ═══════
        Column {
          visible: vortex.installed && root.activeTab === "routing"
          width: parent.width
          spacing: Style.space(8)

          PanelSectionHeader {
            width: parent.width
            text: strings.t("routing.presetsHeader")
            foreground: root.foreground
            fontFamily: root.fontFamily
          }

          GridLayout {
            width: parent.width
            columns: 2
            columnSpacing: Style.space(6)
            rowSpacing: Style.space(6)

            Repeater {
              model: [
                { key: "bypass_lan", labelKey: "preset.bypassLan" },
                { key: "block_ads", labelKey: "preset.blockAds" },
                { key: "direct_domestic", labelKey: "preset.directDomestic" },
                { key: "proxy_all", labelKey: "preset.proxyAll" },
                { key: "tls_fragment", labelKey: "preset.tlsFragment" },
                { key: "ipv6", labelKey: "preset.ipv6" },
                { key: "fake_dns", labelKey: "preset.fakeDns" }
              ]
              delegate: Button {
                required property var modelData
                readonly property bool isOn: Boolean(vortex.presets[modelData.key])
                Layout.fillWidth: true
                text: strings.t(modelData.labelKey)
                iconText: isOn ? "󰄬" : ""
                selected: isOn
                bordered: true
                leftAlign: true
                foreground: root.foreground
                accent: root.accent
                fontFamily: root.fontFamily
                fontSize: Style.font.caption
                onClicked: vortex.togglePreset(modelData.key)
              }
            }
          }

          PlainText {
            width: parent.width
            text: strings.tn("routing.customRulesCount", vortex.ruleCount).arg(Commons.I18n.formatNumber(vortex.ruleCount))
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }
        }

        // ═══════ TAB 3: SECURITY & DIAGNOSTICS ═══════
        Column {
          visible: vortex.installed && root.activeTab === "security"
          width: parent.width
          spacing: Style.space(8)

          RowLayout {
            width: parent.width
            spacing: Style.space(6)

            Button {
              Layout.fillWidth: true
              text: vortex.leaking ? strings.t("security.auditing") : strings.t("security.runAudit")
              iconText: "󰕥"
              iconSpinning: vortex.leaking
              selected: true
              bordered: true
              foreground: root.foreground
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.caption
              onClicked: vortex.runLeakAudit()
            }

            Button {
              text: strings.t("security.restartDaemon")
              iconText: "󰑐"
              bordered: true
              foreground: root.foreground
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.caption
              onClicked: vortex.restartDaemon()
            }
          }

          // Leak check rows
          Column {
            visible: vortex.leakReport !== null
            width: parent.width
            spacing: Style.space(4)

            Repeater {
              model: vortex.leakReport ? vortex.leakReport.checks : []
              delegate: BorderSurface {
                required property var modelData
                width: parent.width
                implicitHeight: checkRow.implicitHeight + Style.space(10)
                radius: Style.cornerRadius
                color: Style.normalFillFor(root.foreground, root.accent)
                borderSpec: Border.controlSpec("normal", modelData.passed ? root.foreground : root.urgent, root.accent)

                RowLayout {
                  id: checkRow
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.leftMargin: Style.space(8)
                  anchors.rightMargin: Style.space(8)
                  spacing: Style.space(8)

                  PlainText {
                    text: modelData.passed ? "󰄬" : "󰅖"
                    color: modelData.passed ? root.accent : root.urgent
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    font.bold: true
                  }

                  Column {
                    Layout.fillWidth: true
                    spacing: 1
                    PlainText {
                      width: parent.width
                      text: modelData.name
                      color: root.foreground
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.caption
                      font.bold: true
                      elide: Text.ElideRight
                    }
                    PlainText {
                      width: parent.width
                      text: modelData.details
                      color: root.dim
                      font.family: root.fontFamily
                      font.pixelSize: Math.max(9, Style.font.caption - 1)
                      elide: Text.ElideRight
                    }
                  }
                }
              }
            }
          }

          // Core version info strip
          BorderSurface {
            width: parent.width
            implicitHeight: coreInfoText.implicitHeight + Style.space(12)
            radius: Style.cornerRadius
            color: Style.normalFillFor(root.foreground, root.accent)
            borderSpec: Border.controlSpec("normal", root.foreground, root.accent)

            PlainText {
              id: coreInfoText
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(10)
              text: "sing-box " + (vortex.singboxVersion || "ready") + "  ·  Xray " + (vortex.xrayVersion || "optional") + "  ·  " + (vortex.daemonOnline ? "vortexd online" : "vortexd standby")
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Math.max(9, Style.font.caption - 1)
              elide: Text.ElideRight
            }
          }
        }

        PanelSeparator {
          visible: vortex.installed
          width: parent.width
        }

        // ═══════ 5. Action Footer Strip ═══════
        RowLayout {
          visible: vortex.installed
          width: parent.width
          spacing: Style.space(6)

          Button {
            Layout.fillWidth: true
            text: strings.t("action.pasteLink")
            iconText: "󰆒"
            bordered: true
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.caption
            tooltipText: Model.escapeMarkup(strings.t("tooltip.pasteLink"))
            onClicked: vortex.pasteFromClipboard()
          }

          Button {
            Layout.fillWidth: true
            text: strings.t("action.openGui")
            iconText: "󰏌"
            bordered: true
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.caption
            onClicked: {
              vortex.openGui()
              root.close()
            }
          }

          Button {
            text: "TUI"
            iconText: "󰆍"
            bordered: true
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.caption
            onClicked: {
              vortex.openTui()
              root.close()
            }
          }
        }
      }
    }
  }
}
