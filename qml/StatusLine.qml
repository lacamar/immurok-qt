import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: line
    property string kind: "hidden"
    property string text
    visible: kind !== "hidden"
    spacing: 8
    Layout.alignment: Qt.AlignHCenter

    BusyIndicator {
        visible: line.kind === "waiting"
        running: visible
        implicitWidth: 20
        implicitHeight: 20
    }
    Icon {
        visible: line.kind === "done" || line.kind === "error"
        name: line.kind === "done" ? "check" : "warning"
        size: 18
        color: line.kind === "done" ? Theme.success : Theme.error
    }
    Txt {
        text: line.text
        horizontalAlignment: Text.AlignHCenter
        Layout.maximumWidth: 420
        tone: line.kind === "done" ? Theme.success : line.kind === "error" ? Theme.error : Theme.dim
    }
}
