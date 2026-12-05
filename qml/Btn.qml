import QtQuick
import QtQuick.Controls

Button {
    id: b
    property string kind: "default"
    property string iconName: ""
    property real iconSize: 16
    readonly property bool iconOnly: text === "" && iconName !== ""
    readonly property bool filled: kind === "accent" || kind === "pill" || kind === "danger"
    readonly property color fill: kind === "accent" || kind === "pill" ? Theme.primary
        : kind === "danger" ? Theme.error
        : kind === "flat" ? "transparent" : Qt.alpha(Theme.fg, 0.08)
    readonly property color textTone: kind === "accent" || kind === "pill" ? Theme.primaryFg
        : kind === "danger" ? Theme.errorFg
        : kind === "flat" && !iconOnly ? Theme.primary : Theme.fg
    implicitHeight: 34
    implicitWidth: iconOnly ? 34 : Math.max(64, row.implicitWidth + leftPadding + rightPadding)
    leftPadding: iconOnly ? 0 : iconName !== "" ? 12 : 16
    rightPadding: iconOnly ? 0 : 16
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    opacity: enabled ? 1 : 0.45
    font.pixelSize: 13
    font.weight: Font.DemiBold
    Accessible.name: text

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
                font: b.font
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    background: Rectangle {
        radius: b.iconOnly ? 8 : height / 2
        color: b.down ? (b.filled ? Qt.darker(b.fill, 1.15) : Qt.alpha(Theme.fg, 0.16))
            : b.hovered && b.enabled ? (b.filled ? Qt.lighter(b.fill, 1.08) : Qt.alpha(Theme.fg, b.kind === "flat" ? 0.07 : 0.12))
            : b.fill
        border.width: b.visualFocus ? 2 : 0
        border.color: Theme.primary
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    HoverHandler { cursorShape: b.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
}
