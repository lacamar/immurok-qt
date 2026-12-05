import QtQuick

Item {
    id: host
    anchors.fill: parent
    z: 200

    ListModel { id: toasts }

    function add(text, secs) {
        toasts.append({ message: String(text), secs: secs || 3, stamp: Date.now() })
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        spacing: 8

        Repeater {
            model: toasts
            Rectangle {
                id: bubble
                required property int index
                required property string message
                required property int secs
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(label.implicitWidth + 32, host.width - 40)
                height: Math.max(44, label.implicitHeight + 20)
                radius: Math.min(22, height / 2)
                color: Theme.toastBackground
                opacity: 0
                scale: 0.94
                Component.onCompleted: { opacity = 1; scale = 1 }
                Behavior on opacity { NumberAnimation { duration: Theme.animMedium } }
                Behavior on scale { NumberAnimation { duration: Theme.animMedium; easing.type: Easing.OutCubic } }
                Accessible.role: Accessible.AlertMessage
                Accessible.name: message
                Text {
                    id: label
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, bubble.width - 32)
                    text: bubble.message
                    textFormat: Text.PlainText
                    color: "white"
                    font.pixelSize: 14
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                }
                Timer {
                    interval: bubble.secs * 1000
                    running: true
                    onTriggered: toasts.remove(bubble.index)
                }
            }
        }
    }
}
