import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import com.immurok.settings

AppWindow {
    id: dialog
    readonly property var args: Rpc.local("auth_args")
    readonly property bool agent: args.agent === true
    readonly property int total: args.timeout
    property real remaining: total
    property int whole: total
    property double startedAt: Date.now()
    property bool shown: false

    title: "immurok"
    visible: true
    width: agent ? 560 : 340
    height: layout.implicitHeight
    minimumWidth: width
    maximumWidth: width
    minimumHeight: layout.implicitHeight
    maximumHeight: layout.implicitHeight

    onFrameSwapped: shown = true
    onClosing: close => {
        const code = Rpc.local("auth_exit", { reason: "close", shown: dialog.shown })
        if (code === null) close.accepted = false
        else Qt.exit(code)
    }

    Timer {
        interval: 250
        repeat: true
        running: dialog.agent
        onTriggered: {
            dialog.remaining = Math.max(0, dialog.total - (Date.now() - dialog.startedAt) / 1000)
            dialog.whole = Math.round(dialog.remaining)
        }
    }

    Timer {
        interval: 900
        running: Util.grabPath() !== ""
        onTriggered: dialog.saveGrab(Util.grabPath(), function(ok) { Qt.exit(ok ? 0 : 3) })
    }

    Timer {
        interval: 400
        running: Util.env("IMMUROK_QT_AUTH_TEST") !== ""
        onTriggered: {
            if (Util.env("IMMUROK_QT_AUTH_TEST") === "close") dialog.close()
            else cancelButton.clicked()
        }
    }

    ColumnLayout {
        id: layout
        width: parent.width
        spacing: 0

        ColumnLayout {
            Layout.fillWidth: true
            Layout.margins: 28
            Layout.bottomMargin: 12
            spacing: 12

            Icon {
                Layout.alignment: Qt.AlignHCenter
                name: dialog.agent ? "key" : "fingerprint"
                size: 56
                color: dialog.agent ? Theme.primary : Theme.dim
            }
            Txt {
                Layout.alignment: Qt.AlignHCenter
                text: dialog.agent ? "Agent authorization request" : "Fingerprint authentication"
                strong: true
                font.pixelSize: 22
            }
            Txt {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: 300
                horizontalAlignment: Text.AlignHCenter
                dim: true
                text: dialog.agent ? "The agent is requesting permission to run a command. Touch fingerprint to approve:"
                    : "Touch the fingerprint sensor to authenticate"
            }
            Card {
                visible: dialog.agent && dialog.args.command !== ""
                Layout.fillWidth: true
                pad: 8
                TextEdit {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 6
                    readOnly: true
                    selectByMouse: true
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.WrapAtWordBoundaryOrAnywhere
                    font.family: Theme.mono
                    font.pixelSize: 13
                    color: Theme.fg
                    text: Util.oneLine(dialog.args.command || "", 300)
                }
            }
            BusyIndicator { Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 4; running: true; implicitWidth: 24; implicitHeight: 24 }
        }

        RowLayout {
            visible: dialog.agent
            Layout.fillWidth: true
            Layout.leftMargin: 28
            Layout.rightMargin: 28
            Layout.topMargin: 4
            Layout.bottomMargin: 8
            spacing: 8
            Bar { Layout.fillWidth: true; implicitHeight: 8; fraction: dialog.remaining / dialog.total }
            Txt { Layout.preferredWidth: 36; text: dialog.whole + "s"; small: true; dim: true; horizontalAlignment: Text.AlignRight }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 12
            Item { Layout.fillWidth: true }
            Btn { id: cancelButton; text: "Cancel"; kind: dialog.agent ? "danger" : "pill"; onClicked: Qt.exit(Rpc.local("auth_exit", { reason: "cancel" })) }
        }
    }
}
