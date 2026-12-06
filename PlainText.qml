import QtQuick
import qs.Commons
import qs.Commons as Commons

// Security-hardened PlainText wrapper.
// QML Text defaults to Text.AutoText, which could interpret markup-shaped
// strings from external configs, node names, or command output as rich text.
Text {
  textFormat: Text.PlainText
  color: Commons.Color.foreground
  font.family: Style.font.family
  font.pixelSize: Style.font.body
}
