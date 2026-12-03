import QtQuick
import QtQuick.Layouts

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
        anchors.bottomMargin: 18
        spacing: 8

        Repeater {
            model: toasts
            Rectangle {
                id: pill
                required property int index
                required property string message
                required property int secs
                width: Math.min(label.implicitWidth + 36, host.width - 40)
                height: label.implicitHeight + 20
                radius: 10
                color: Theme.dark ? Theme.fg : Theme.fg
                opacity: 0.96
                Txt {
                    id: label
                    anchors.centerIn: parent
                    width: parent.width - 36
                    text: pill.message
                    tone: Theme.surface
                    horizontalAlignment: Text.AlignHCenter
                }
                Timer {
                    interval: pill.secs * 1000
                    running: true
                    onTriggered: toasts.remove(pill.index)
                }
            }
        }
    }
}
