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
    Behavior on opacity { NumberAnimation { duration: modal.open ? 180 : 120; easing.type: modal.open ? Easing.OutCubic : Easing.InCubic } }

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onClicked: if (modal.dismissible) modal.dismissed()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(modal.cardWidth, modal.width - 48)
        height: Math.min(content.implicitHeight + 48, modal.height - 48)
        radius: Theme.radiusLarge
        color: Theme.surface
        border.color: Theme.dark ? Theme.border : "transparent"
        border.width: 1
        scale: modal.open ? 1 : 0.96
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14
        }
    }

    Keys.onEscapePressed: if (modal.dismissible) modal.dismissed()
    onOpenChanged: if (open) forceActiveFocus()
}
