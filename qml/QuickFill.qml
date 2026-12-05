import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

AppWindow {
    id: panel
    objectName: "quickfill"
    flags: Qt.Dialog | Qt.FramelessWindowHint
    title: "immurok quick-fill"
    width: 480
    height: layout.implicitHeight + 16

    property var all: []
    property var shown: []
    property int selected: 0
    property string phase: "listing"
    property string waitingName: ""
    property string hintText: ""
    property bool wasActive: false
    property bool holding: false
    property string pendingValue: ""
    property int notifyId: 0
    signal holdEnded

    function open() {
        if (visible) {
            raise()
            requestActivate()
            return
        }
        search.text = ""
        phase = "listing"
        hintText = ""
        wasActive = false
        visible = true
        raise()
        requestActivate()
        search.forceActiveFocus()
        Rpc.call("keys_list", {}, function(ok, value) {
            if (!ok) return
            panel.all = value.entries
            panel.refill()
        })
    }

    function refill() {
        const q = search.text.trim().toLowerCase()
        shown = all.filter(function(e) {
            return e.name.toLowerCase().includes(q) || e.service.toLowerCase().includes(q)
        })
        selected = 0
    }

    function move(delta) {
        if (shown.length === 0) return
        selected = Math.max(0, Math.min(shown.length - 1, selected + delta))
        list.positionViewAtIndex(selected, ListView.Contain)
    }

    function subtitle(entry) {
        return entry.category === "otp" ? (entry.service === "" ? "OTP" : entry.service)
            : entry.category === "api" ? "API" : "SSH public key"
    }

    function activate() {
        if (phase !== "listing" || shown.length === 0) return
        const entry = shown[selected]
        if (entry.category === "ssh") { deliver(entry.line); return }
        phase = "waiting"
        waitingName = entry.name
        hintText = ""
        Rpc.call("key_get", { category: entry.category, name: entry.name }, function(ok, value) {
            if (phase !== "waiting") return
            if (ok) deliver(value)
            else backToListing(Rpc.friendly(value))
        })
    }

    function backToListing(message) {
        phase = "listing"
        hintText = message
        search.forceActiveFocus()
        hintTimer.restart()
    }

    function deliver(value) {
        phase = "delivering"
        Util.copy(value)
        Rpc.call("notify", { body: "Copied to clipboard, cleared in 30 s" }, function(ok, id) { if (ok) panel.notifyId = id })
        pendingValue = value
        holding = true
        clearTimer.restart()
        close()
    }

    onClosing: {
        if (phase === "waiting") Rpc.call("cancel_gate", {})
        phase = "listing"
    }

    onActiveChanged: {
        if (active) { wasActive = true; return }
        if (wasActive && phase === "listing" && visible && !previewMode) close()
    }

    Timer { id: hintTimer; interval: 1500; onTriggered: panel.hintText = "" }

    Timer {
        id: clearTimer
        interval: 30000
        onTriggered: {
            if (Rpc.local("clipboard_get") === panel.pendingValue) Util.copy("")
            if (panel.notifyId > 0) Rpc.call("notify_close", { id: panel.notifyId })
            panel.pendingValue = ""
            panel.holding = false
            panel.holdEnded()
        }
    }

    ColumnLayout {
        id: layout
        x: 8
        y: 8
        width: parent.width - 16
        spacing: 6

        TextField {
            id: search
            Layout.fillWidth: true
            placeholderText: "Search OTP / API / SSH…"
            implicitHeight: 36
            leftPadding: 32
            rightPadding: 12
            color: Theme.textPrimary
            placeholderTextColor: Theme.textSecondary
            selectionColor: Theme.accentSoft
            selectedTextColor: Theme.textPrimary
            font.pixelSize: 13
            background: Rectangle {
                radius: height / 2
                color: Theme.chipBackground
                border.width: search.activeFocus ? 2 : 0
                border.color: Theme.focusRing
                Icon {
                    name: "search"
                    size: 15
                    color: Theme.textSecondary
                    anchors.left: parent.left
                    anchors.leftMargin: 11
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            enabled: panel.phase === "listing"
            onTextChanged: panel.refill()
            onAccepted: panel.activate()
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Down) { panel.move(1); event.accepted = true }
                else if (event.key === Qt.Key_Up) { panel.move(-1); event.accepted = true }
                else if (event.key === Qt.Key_Escape) { panel.close(); event.accepted = true }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.min(320, Math.max(list.contentHeight, 44))
            color: Theme.surfaceSunken
            border.color: Theme.border
            radius: Theme.radiusMedium
            clip: true

            ListView {
                id: list
                anchors.fill: parent
                model: panel.shown
                enabled: panel.phase === "listing"
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                delegate: Rectangle {
                    id: item
                    required property int index
                    required property var modelData
                    width: list.width
                    height: 52
                    radius: Theme.radiusSmall
                    color: panel.selected === index ? Theme.accentSoft : "transparent"
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 0
                        Item { Layout.fillHeight: true }
                        Txt { Layout.fillWidth: true; text: item.modelData.name; wrapMode: Text.NoWrap; elide: Text.ElideRight }
                        Txt { Layout.fillWidth: true; text: panel.subtitle(item.modelData); small: true; dim: true; wrapMode: Text.NoWrap; elide: Text.ElideRight }
                        Item { Layout.fillHeight: true }
                    }
                    TapHandler { onTapped: { panel.selected = item.index; panel.activate() } }
                }
            }
        }

        ColumnLayout {
            visible: panel.phase === "waiting"
            Layout.fillWidth: true
            spacing: 4
            Bar {
                id: countdown
                Layout.fillWidth: true
                implicitHeight: 18
                fraction: 1
                label: "Touch the device to read \"" + panel.waitingName + "\"…"
                NumberAnimation on fraction { from: 1; to: 0; duration: 30000; running: panel.phase === "waiting" }
            }
        }

        StatusLine { kind: panel.hintText === "" ? "hidden" : "error"; text: panel.hintText }
    }
}
