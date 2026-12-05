import QtQuick

Rectangle {
    id: bar
    property real fraction: 0
    property string label
    property color tone: Theme.accent
    implicitHeight: 14
    implicitWidth: 200
    radius: height / 2
    color: Qt.alpha(Theme.textPrimary, 0.15)

    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, bar.fraction))
        height: parent.height
        radius: height / 2
        color: bar.tone
    }

    Text {
        visible: bar.label !== ""
        anchors.centerIn: parent
        text: bar.label
        font.pixelSize: 10
        color: Theme.textPrimary
    }
}
