import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: side
    property var dev: null
    readonly property bool up: dev !== null && !dev.down
    readonly property bool connected: up && dev.status.connected
    readonly property bool paired: up && dev.paired
    readonly property bool unpaired: up && dev.status.device_unpaired
    property string connText: ""
    spacing: 12

    readonly property string bluetoothText: connected ? "Bluetooth: connected"
        : (up && dev.status.link_up) ? "Bluetooth: connected, device starting up…" : "Bluetooth: not connected"
    readonly property string linkText: unpaired ? "Link: no longer linked"
        : paired ? "Link: linked" : connected ? "Link: not linked" : "Link: shown once connected"
    readonly property string iconName: connected ? "bluetooth" : paired ? "bluetooth" : "bluetooth-off"

    Icon {
        Layout.alignment: Qt.AlignTop
        name: side.iconName
        size: 32
        color: side.connected && side.paired && !side.unpaired ? Theme.accent : Theme.textPrimary
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 3
        Txt {
            Layout.fillWidth: true
            text: side.up && dev.status.name !== "" ? dev.status.name : "immurok"
            strong: true
            font.pixelSize: 17
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }
        Txt {
            Layout.fillWidth: true
            text: side.dev === null ? "Connecting to daemon…" : !side.up ? "Daemon unavailable" : side.bluetoothText + "\n" + side.linkText
            small: true
            dim: true
        }
        RowLayout {
            visible: side.connected
            Layout.fillWidth: true
            spacing: 6
            Bar {
                Layout.fillWidth: true
                implicitHeight: 8
                fraction: side.connected ? Math.min(100, side.dev.status.battery) / 100 : 0
            }
            Txt { text: side.connected ? Math.min(100, side.dev.status.battery) + "%" : ""; small: true }
        }
        Btn {
            visible: side.connected
            kind: "flat"
            implicitHeight: 22
            implicitWidth: label.implicitWidth + 8
            padding: 0
            onClicked: {
                side.connText = "Reading connection parameters from the device…"
                popup.open()
                Rpc.call("conn_params", {}, function(ok, value) {
                    side.connText = ok ? value.markup : "Could not read the connection parameters: " + Util.escapeHtml(Rpc.friendly(value))
                })
            }
            contentItem: Txt { id: label; text: side.connected ? "Firmware " + side.dev.status.fw_version : ""; small: true; dim: true; wrapMode: Text.NoWrap }
            background: Item {}

            Popup {
                id: popup
                y: parent.height + 4
                width: 320
                padding: 12
                background: Rectangle { color: Theme.surface; border.color: Theme.border; radius: 10 }
                contentItem: Txt { text: side.connText; textFormat: Text.RichText; width: 296 }
            }
        }
    }
}
