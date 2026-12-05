import QtQuick
import QtQuick.Controls

Switch {
    id: control
    property string label: ""
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    Accessible.name: label
    padding: 0
    implicitWidth: 44
    implicitHeight: 26

    indicator: Rectangle {
        implicitWidth: 44
        implicitHeight: 26
        x: control.leftPadding
        y: (control.height - height) / 2
        radius: height / 2
        color: control.checked ? Theme.accent : Qt.alpha(Theme.textPrimary, control.hovered ? 0.24 : 0.18)
        opacity: control.enabled ? 1 : 0.45
        border.width: control.visualFocus ? 2 : 0
        border.color: Theme.textPrimary
        Behavior on color { ColorAnimation { duration: 120 } }

        Rectangle {
            width: 20
            height: 20
            radius: 10
            y: 3
            x: control.checked ? parent.width - width - 3 : 3
            color: "white"
            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }
    }
    contentItem: Item {}
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
