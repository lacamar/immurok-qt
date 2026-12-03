import QtQuick
import QtQuick.Controls

Label {
    property bool dim: false
    property bool strong: false
    property bool small: false
    property color tone: dim ? Theme.dim : Theme.onSurface
    color: tone
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    font.bold: strong
    font.pixelSize: small ? 12 : 14
}
