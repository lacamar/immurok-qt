import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: group
    property string title
    property string description
    property bool boxed: true
    property alias headerActions: actions.data
    default property alias rows: box.data
    Layout.fillWidth: true
    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Txt {
                Layout.fillWidth: true
                text: group.title
                strong: true
                font.pixelSize: 16
            }
            Txt {
                Layout.fillWidth: true
                visible: text !== ""
                text: group.description
                small: true
                dim: true
            }
        }
        RowLayout {
            id: actions
            spacing: 6
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: box.implicitHeight - 1
        radius: Theme.radius
        color: group.boxed ? Theme.card : "transparent"
        border.color: Theme.border
        border.width: group.boxed ? 1 : 0
        clip: true
        ColumnLayout {
            id: box
            width: parent.width
            spacing: 0
        }
    }
}
