import QtQuick
import QtQuick.Layouts

Item {
    id: modal
    property bool open: false
    property bool dismissible: true
    property real cardWidth: 400
    default property alias body: content.data
    signal dismissed

    anchors.fill: parent
    z: 100
    visible: opacity > 0
    opacity: open ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 120 } }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: Theme.dark ? 0.55 : 0.35
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onClicked: if (modal.dismissible) modal.dismissed()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(modal.cardWidth, modal.width - 32)
        height: Math.min(content.implicitHeight + 48, modal.height - 32)
        radius: 14
        color: Theme.surface
        border.color: Theme.border
        border.width: 1

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 24
            spacing: 12
        }
    }

    Keys.onEscapePressed: if (modal.dismissible) modal.dismissed()
    onOpenChanged: if (open) forceActiveFocus()
}
