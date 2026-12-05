import QtQuick

Item {
    id: root
    property string tone: ""
    property real size: 8
    readonly property color color: tone === "success" ? Theme.success
        : tone === "warning" ? Theme.warning
        : tone === "danger" ? Theme.danger
        : tone === "accent" ? Theme.accent : Theme.textSecondary

    implicitWidth: size
    implicitHeight: size
    Accessible.ignored: true

    Rectangle {
        visible: root.tone === "success" || root.tone === "accent"
        anchors.fill: parent
        radius: width / 2
        color: root.color
    }
    Rectangle {
        visible: root.tone === "warning"
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: root.color
    }
    Rectangle {
        visible: root.tone === "danger"
        anchors.centerIn: parent
        width: root.size * 0.78
        height: width
        rotation: 45
        radius: 1.5
        color: root.color
    }
    Rectangle {
        visible: ["success", "accent", "warning", "danger"].indexOf(root.tone) < 0
        anchors.centerIn: parent
        width: root.size
        height: 2.5
        radius: 1
        color: root.color
    }
}
