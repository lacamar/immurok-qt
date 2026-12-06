import QtQuick
import QtQuick.Controls

AbstractButton {
    id: root
    property string glyph: ""
    property string label: ""
    property bool selected: false

    implicitHeight: 40
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    Accessible.role: Accessible.PageTab
    Accessible.name: label
    Accessible.selected: selected

    background: Rectangle {
        radius: Theme.radiusSmall
        color: root.selected ? Theme.accentSoft : root.hovered ? Theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: Theme.radiusSmall + 3
            color: "transparent"
            border.width: 2
            border.color: Theme.focusRing
            visible: root.visualFocus
        }
    }

    contentItem: Item {
        Icon {
            id: icon
            name: root.glyph
            size: 18
            color: root.selected ? Theme.accentText : Theme.textPrimary
            anchors.verticalCenter: parent.verticalCenter
            x: 10
        }
        Text {
            text: root.label
            color: root.selected ? Theme.accentText : Theme.textPrimary
            font.pixelSize: 14
            font.weight: root.selected ? Font.DemiBold : Font.Normal
            elide: Text.ElideRight
            anchors.left: icon.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
