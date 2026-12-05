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
        spacing: 8
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignBottom
            spacing: 2
            Txt {
                Layout.fillWidth: true
                text: group.title
                small: true
                dim: true
                strong: true
                topPadding: 4
                Accessible.role: Accessible.Heading
                Accessible.name: text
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
            Layout.alignment: Qt.AlignBottom
            spacing: 6
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: box.implicitHeight - (group.boxed ? 1 : 0)
        radius: Theme.radiusMedium
        color: group.boxed ? Theme.surfaceSunken : "transparent"
        border.color: Theme.border
        border.width: group.boxed ? 1 : 0
        clip: group.boxed
        ColumnLayout {
            id: box
            width: parent.width
            spacing: 0
        }
    }
}
