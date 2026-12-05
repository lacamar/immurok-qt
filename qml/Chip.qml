import QtQuick

Rectangle {
    id: root
    property string text: ""
    property string tone: ""
    property bool dot: true

    implicitWidth: row.implicitWidth + 16
    implicitHeight: 22
    radius: height / 2
    color: tone === "" ? Qt.alpha(Theme.textPrimary, 0.08) : Qt.alpha(mark.color, 0.16)
    visible: text.length > 0
    Accessible.role: Accessible.StaticText
    Accessible.name: text

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        StatusDot {
            id: mark
            visible: root.dot
            tone: root.tone
            size: 7
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: root.text
            color: root.tone === "" ? Theme.textSecondary : mark.color
            font.pixelSize: 11
            font.weight: Font.DemiBold
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
