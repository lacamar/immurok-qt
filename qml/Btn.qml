import QtQuick
import QtQuick.Controls

Button {
    id: b
    property string kind: "default"
    property string iconName: ""
    property real iconSize: 16
    readonly property color textTone: kind === "accent" || kind === "pill" ? Theme.onPrimary : kind === "danger" ? Theme.onError : Theme.onSurface
    implicitHeight: 34
    implicitWidth: Math.max(34, row.implicitWidth + 28)
    hoverEnabled: true
    opacity: enabled ? 1 : 0.45

    contentItem: Item {
        implicitWidth: row.implicitWidth
        implicitHeight: row.implicitHeight
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6
            Icon {
                visible: b.iconName !== ""
                name: b.iconName
                size: b.iconSize
                color: b.textTone
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                visible: b.text !== ""
                text: b.text
                color: b.textTone
                font.pixelSize: 14
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    background: Rectangle {
        radius: b.kind === "pill" ? height / 2 : 8
        color: {
            const base = b.kind === "accent" || b.kind === "pill" ? Theme.primary
                : b.kind === "danger" ? Theme.error
                : b.kind === "flat" ? "transparent" : Theme.card
            if (b.down) return Qt.darker(base === "transparent" ? Theme.hoverFill : base, 1.15)
            if (b.hovered) return base === "transparent" ? Theme.hoverFill : Qt.lighter(base, 1.08)
            return base
        }
        border.width: b.kind === "default" ? 1 : 0
        border.color: Theme.border
    }
}
