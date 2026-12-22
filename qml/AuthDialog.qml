import QtQuick
import QtQuick.Layouts
import com.immurok.settings

AppWindow {
    id: dialog
    readonly property var args: Rpc.local("auth_args")
    readonly property bool agent: args.agent === true
    readonly property string command: agent ? Util.oneLine(args.command || "", 300) : ""
    readonly property int total: args.timeout
    property real remaining: total
    property int whole: total
    property double startedAt: Date.now()
    property bool shown: false
    readonly property real contentWidth: Math.max(heading.implicitWidth,
        Math.min(commandMetrics.advanceWidth + 20, commandMetrics.averageCharacterWidth * 64))

    title: "immurok"
    visible: true
    width: layout.implicitWidth
    height: layout.implicitHeight
    minimumWidth: layout.implicitWidth
    maximumWidth: layout.implicitWidth
    minimumHeight: layout.implicitHeight
    maximumHeight: layout.implicitHeight

    onFrameSwapped: shown = true
    onClosing: close => {
        if (dialog.shown) Qt.exit(1)
        else close.accepted = false
    }

    TextMetrics {
        id: commandMetrics
        font.family: Theme.mono
        font.pixelSize: 12
        text: dialog.command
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
            else if (Util.env("IMMUROK_QT_AUTH_TEST") === "early-close") {
                dialog.shown = false
                dialog.close()
                Qt.exit(dialog.visible ? 0 : 1)
            } else cancelButton.clicked()
        }
    }

    ColumnLayout {
        id: layout
        spacing: 0

        ColumnLayout {
            Layout.margins: 24
            Layout.bottomMargin: 16
            Layout.preferredWidth: dialog.contentWidth
            spacing: 14

            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 72
                implicitHeight: 72

                Rectangle {
                    id: pulse
                    anchors.centerIn: parent
                    width: parent.width
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.accent
                    SequentialAnimation on scale {
                        loops: Animation.Infinite
                        NumberAnimation { from: 0.7; to: 1; duration: 1100; easing.type: Easing.OutCubic }
                        PauseAnimation { duration: 300 }
                    }
                    opacity: 1.15 - pulse.scale
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 52
                    height: width
                    radius: width / 2
                    color: Theme.accentSoft
                }
                Icon {
                    anchors.centerIn: parent
                    name: dialog.agent ? "key" : "fingerprint"
                    size: 32
                    color: Theme.accent
                }
            }
            Txt {
                id: heading
                Layout.alignment: Qt.AlignHCenter
                wrapMode: Text.NoWrap
                text: dialog.agent ? "Agent authorization request" : "Fingerprint authentication"
                strong: true
                font.pixelSize: 18
            }
            Txt {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                dim: true
                text: dialog.agent ? "The agent is requesting permission to run a command. Touch fingerprint to approve:"
                    : "Touch the fingerprint sensor to authenticate"
            }
            Rectangle {
                visible: dialog.command !== ""
                Layout.fillWidth: true
                implicitHeight: commandText.implicitHeight + 20
                radius: Theme.radiusSmall
                color: Theme.chipBackground
                border.color: Theme.border
                TextEdit {
                    id: commandText
                    anchors.fill: parent
                    anchors.margins: 10
                    readOnly: true
                    selectByMouse: true
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.WrapAnywhere
                    font: commandMetrics.font
                    color: Theme.textPrimary
                    selectionColor: Theme.accentSoft
                    selectedTextColor: Theme.textPrimary
                    text: dialog.command
                    Accessible.role: Accessible.StaticText
                    Accessible.name: "Command"
                    Accessible.description: text
                }
            }
            RowLayout {
                visible: dialog.agent
                Layout.fillWidth: true
                spacing: 10
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 10
                    readonly property real fraction: dialog.remaining / dialog.total
                    Accessible.role: Accessible.ProgressBar
                    Accessible.name: dialog.whole + " seconds left"
                    Rectangle {
                        id: track
                        anchors.fill: parent
                        radius: height / 2
                        color: Theme.chipBackground
                    }
                    Rectangle {
                        visible: parent.fraction > 0
                        width: Math.max(height, track.width * Math.min(1, parent.fraction))
                        height: parent.height
                        radius: height / 2
                        color: parent.fraction <= 0.25 ? Theme.danger : parent.fraction <= 0.5 ? Theme.warning : Theme.accent
                        Behavior on width { NumberAnimation { duration: Theme.animMedium } }
                    }
                }
                Txt {
                    id: countdown
                    Layout.preferredWidth: countdownMetrics.advanceWidth
                    horizontalAlignment: Text.AlignRight
                    text: dialog.whole + "s"
                    small: true
                    dim: true
                    font.family: Theme.mono
                    TextMetrics { id: countdownMetrics; font: countdown.font; text: dialog.total + "s" }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.border }

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 14
            spacing: 10
            Item { Layout.fillWidth: true }
            Btn { id: cancelButton; text: "Cancel"; kind: dialog.agent ? "danger" : "default"; onClicked: Qt.exit(1) }
        }
    }
}
