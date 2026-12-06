import QtQuick
import qs.Commons
import qs.Commons as Commons

// Smooth anti-aliased dual-series Bezier sparkline for live Download/Upload
// throughput inside the Vortex Omarchy panel. Paints only when samples update.
Item {
  id: root

  property var rxSeries: []
  property var txSeries: []
  property color primaryColor: Commons.Color.accent
  property color secondaryColor: Qt.darker(Commons.Color.foreground, 1.25)
  property color gridColor: Qt.alpha(Commons.Color.foreground, 0.12)
  property color labelColor: Qt.darker(Commons.Color.foreground, 1.5)
  property string fontFamily: Style.font.family
  property string peakLabel: ""

  implicitHeight: Style.space(58)

  onRxSeriesChanged: canvas.requestPaint()
  onTxSeriesChanged: canvas.requestPaint()
  onPrimaryColorChanged: canvas.requestPaint()
  onSecondaryColorChanged: canvas.requestPaint()
  onGridColorChanged: canvas.requestPaint()
  onWidthChanged: canvas.requestPaint()
  onHeightChanged: canvas.requestPaint()

  Canvas {
    id: canvas
    anchors.fill: parent
    antialiasing: true
    renderStrategy: Canvas.Cooperative

    onPaint: {
      var ctx = getContext("2d")
      var w = width
      var h = height
      ctx.reset()
      if (w < 20 || h < 16) return

      var padTop = 14
      var padBot = 5
      var padLeft = 2
      var padRight = 4
      var plotW = w - padLeft - padRight
      var plotH = h - padTop - padBot

      // Subtle dashed baseline & mid gridlines
      ctx.save()
      ctx.strokeStyle = root.gridColor
      ctx.lineWidth = 1
      ctx.setLineDash([2, 4])
      for (var g = 0; g <= 2; g++) {
        var gy = Math.round(padTop + (plotH * g) / 2) + 0.5
        ctx.beginPath()
        ctx.moveTo(padLeft, gy)
        ctx.lineTo(w - padRight, gy)
        ctx.stroke()
      }
      ctx.restore()

      var rx = Array.isArray(root.rxSeries) ? root.rxSeries : []
      var tx = Array.isArray(root.txSeries) ? root.txSeries : []
      var maxVal = 1024 // 1 KB/s floor so idle curves sit calmly near baseline
      var i
      for (i = 0; i < rx.length; i++) {
        var vr = Number(rx[i]) || 0
        if (vr > maxVal) maxVal = vr
      }
      for (i = 0; i < tx.length; i++) {
        var vt = Number(tx[i]) || 0
        if (vt > maxVal) maxVal = vt
      }
      maxVal *= 1.15

      function buildPoints(series) {
        var pts = []
        if (series.length < 2) return pts
        var n = series.length
        for (var j = 0; j < n; j++) {
          var v = Math.max(0, Number(series[j]) || 0)
          var px = padLeft + (plotW * j) / (n - 1)
          var py = padTop + plotH - (v / maxVal) * plotH
          pts.push({ x: px, y: py })
        }
        return pts
      }

      function traceSmooth(pts) {
        ctx.beginPath()
        ctx.moveTo(pts[0].x, pts[0].y)
        for (var j = 1; j < pts.length; j++) {
          var prev = pts[j - 1]
          var curr = pts[j]
          var cx = (prev.x + curr.x) / 2
          ctx.bezierCurveTo(cx, prev.y, cx, curr.y, curr.x, curr.y)
        }
      }

      // Secondary series (Upload)
      var txPts = buildPoints(tx)
      if (txPts.length >= 2) {
        traceSmooth(txPts)
        ctx.strokeStyle = Qt.alpha(root.secondaryColor, 0.72)
        ctx.lineWidth = 1.35
        ctx.stroke()
      }

      // Primary series (Download) with soft vertical gradient fill + glow endpoint
      var rxPts = buildPoints(rx)
      if (rxPts.length >= 2) {
        traceSmooth(rxPts)
        ctx.lineTo(rxPts[rxPts.length - 1].x, padTop + plotH)
        ctx.lineTo(rxPts[0].x, padTop + plotH)
        ctx.closePath()
        var grad = ctx.createLinearGradient(0, padTop, 0, padTop + plotH)
        grad.addColorStop(0.0, Qt.alpha(root.primaryColor, 0.28))
        grad.addColorStop(1.0, Qt.alpha(root.primaryColor, 0.02))
        ctx.fillStyle = grad
        ctx.fill()

        traceSmooth(rxPts)
        ctx.strokeStyle = root.primaryColor
        ctx.lineWidth = 1.8
        ctx.stroke()

        var last = rxPts[rxPts.length - 1]
        ctx.beginPath()
        ctx.arc(last.x, last.y, 4.2, 0, Math.PI * 2)
        ctx.fillStyle = Qt.alpha(root.primaryColor, 0.25)
        ctx.fill()

        ctx.beginPath()
        ctx.arc(last.x, last.y, 2.2, 0, Math.PI * 2)
        ctx.fillStyle = root.primaryColor
        ctx.fill()
      }
    }
  }

  PlainText {
    visible: root.peakLabel !== ""
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: 2
    anchors.rightMargin: 4
    text: root.peakLabel
    color: root.labelColor
    font.family: root.fontFamily
    font.pixelSize: Math.max(9, Style.font.caption - 1)
  }
}
