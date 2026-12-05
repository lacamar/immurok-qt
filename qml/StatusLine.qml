import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: line
    property string kind: "hidden"
    property string text
    readonly property color toneColor: kind === "done" ? Theme.success : kind === "error" ? Theme.danger : Theme.textSecondary
    visible: kind !== "hidden"
    Layout.alignment: Qt.AlignHCenter
    implicitWidth: row.implicitWidth + 20
    implicitHeight: Math.max(30, row.implicitHeight + 10)
    radius: Math.min(15, height / 2)
    color: kind === "waiting" ? Theme.chipBackground : Qt.alpha(toneColor, Theme.dark ? 0.18 : 0.1)
    Accessible.role: Accessible.StaticText
    Accessible.name: text

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8

        BusyIndicator {
            visible: line.kind === "waiting"
            running: visible
            implicitWidth: 16
            implicitHeight: 16
        }
        Icon {
            visible: line.kind === "done" || line.kind === "error"
            name: line.kind === "done" ? "check" : "warning"
            size: 15
            color: line.toneColor
        }
        Txt {
            text: line.text
            small: true
            strong: true
            horizontalAlignment: Text.AlignHCenter
            Layout.maximumWidth: 420
            tone: line.toneColor
        }
    }
}
