import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Native vector Vortex emblem rendered via Canvas so it stays razor-sharp at
// both 14px bar-icon scale and 36px panel-hero scale across any DPI or theme.
Item {
  id: root

  property real iconSize: Style.font.icon
  property color color: Commons.Color.foreground
  property color accentColor: Commons.Color.accent
  property color badgeColor: Commons.Color.urgent
  property bool connected: false
  property bool shielded: false
  property bool busy: false
  property bool warning: false

  width: iconSize
  height: iconSize
  implicitWidth: iconSize
  implicitHeight: iconSize

  onColorChanged: mark.requestPaint()
  onAccentColorChanged: mark.requestPaint()
  onConnectedChanged: mark.requestPaint()
  onShieldedChanged: mark.requestPaint()
  onIconSizeChanged: mark.requestPaint()

  Canvas {
    id: mark
    anchors.fill: parent
    antialiasing: true
    renderStrategy: Canvas.Cooperative

    opacity: root.busy ? pulseVal : 1.0
    property real pulseVal: 1.0

    SequentialAnimation on pulseVal {
      running: root.busy && Style.duration(1) > 0
      loops: Animation.Infinite
      NumberAnimation { to: 0.45; duration: Style.duration(650); easing.type: Easing.InOutSine }
      NumberAnimation { to: 1.0; duration: Style.duration(650); easing.type: Easing.InOutSine }
    }

    onPaint: {
      var ctx = getContext("2d")
      var w = width
      var h = height
      ctx.reset()
      if (w <= 0 || h <= 0) return

      var compact = (w <= 20)
      var strokeW = Math.max(1.7, w * (compact ? 0.16 : 0.13))
      ctx.lineCap = "round"
      ctx.lineJoin = "round"

      // Outer crisp ring when connected or shielded
      if (root.connected || root.shielded) {
        var r = Math.min(w, h) * 0.44
        ctx.beginPath()
        ctx.arc(w / 2, h / 2, r, 0, Math.PI * 2)
        ctx.strokeStyle = root.connected ? Qt.alpha(root.accentColor, 0.45) : Qt.alpha(root.color, 0.25)
        ctx.lineWidth = Math.max(1.0, w * 0.07)
        ctx.stroke()
      }

      // Signature Vortex chevron "V"
      var padX = w * (compact ? 0.24 : 0.21)
      var topY = h * (compact ? 0.27 : 0.24)
      var botY = h * (compact ? 0.77 : 0.78)
      var midX = w * 0.50

      ctx.beginPath()
      ctx.moveTo(padX, topY)
      ctx.lineTo(midX, botY)
      ctx.lineTo(w - padX, topY)
      ctx.strokeStyle = root.connected ? root.accentColor : root.color
      ctx.lineWidth = strokeW
      ctx.stroke()

      // Inner kinetic V highlight at hero/panel scale (>= 22px)
      if (!compact) {
        ctx.beginPath()
        ctx.moveTo(w * 0.36, h * 0.26)
        ctx.lineTo(midX, h * 0.54)
        ctx.lineTo(w * 0.64, h * 0.26)
        ctx.strokeStyle = root.connected ? root.color : Qt.alpha(root.color, 0.45)
        ctx.lineWidth = Math.max(1.2, strokeW * 0.65)
        ctx.stroke()
      }
    }
  }

  // Crisp shield-armed corner dot (only when nftables kill-switch is armed)
  BorderSurface {
    visible: root.shielded && !root.warning
    width: Math.max(5, Math.round(root.iconSize * 0.32))
    height: width
    radius: width / 2
    color: root.accentColor
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    borderSpec: Border.flat(Commons.Color.popups.background, 1)
  }

  // Alert / warning badge (daemon offline or setup attention needed)
  BorderSurface {
    visible: root.warning
    width: Math.max(7, Math.round(root.iconSize * 0.42))
    height: width
    radius: width / 2
    color: root.badgeColor
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    borderSpec: Border.flat(Commons.Color.popups.background, 1)

    Text {
      textFormat: Text.PlainText
      anchors.centerIn: parent
      text: "!"
      color: Commons.Color.background
      font.family: Style.font.family
      font.pixelSize: Math.max(6, Math.round(parent.height * 0.72))
      font.bold: true
    }
  }
}
