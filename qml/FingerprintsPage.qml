import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: page
    property var win
    property bool active: false
    property string view: "loading"
    property int bitmap: 0
    property bool hostsSupported: false
    property bool busy: false
    property bool loading: false
    property bool haveData: false
    property var info: Rpc.local("fp_slots", { bitmap: 0 })
    property var names: []
    readonly property bool connected: win !== null && win.connected
    readonly property bool free: connected && !busy && !loading
    implicitHeight: 400

    function load() {
        if (loading) return
        loading = true
        if (!haveData) view = "loading"
        Rpc.call("fp_list", {}, function(ok, value) {
            loading = false
            if (ok) {
                haveData = true
                bitmap = value.bitmap
                hostsSupported = value.hosts_supported
                info = Rpc.local("fp_slots", { bitmap: value.bitmap })
                names = Rpc.local("gui_get").names
                view = "content"
            } else {
                haveData = false
                if (win.visible && String(value).indexOf("NOT_CONNECTED") < 0) win.toast("Daemon unavailable: " + value)
                view = "disconnected"
            }
        })
    }

    onActiveChanged: if (active) load()
    onConnectedChanged: if (active && !busy && !loading) load()
    Component.onCompleted: load()

    function nameOf(slot) {
        return slot === 5 ? "Switch Host" : names[slot]
    }

    function add(slot) {
        if (busy) return
        const start = function() {
            busy = true
            win.enroll(slot, function(outcome) {
                busy = false
                if (outcome === "enrolled") win.toast("Fingerprint enrolled successfully!")
                if (outcome !== "cancelled") load()
            })
        }
        if (info.any) {
            win.confirm("Add a New Fingerprint",
                "The device first asks you to verify with an already-enrolled finger. After that, switch to the NEW finger.",
                "Start", function(yes) { if (yes) start() })
        } else start()
    }

    function remove(slot) {
        if (busy) return
        const name = nameOf(slot)
        win.confirm("Delete \"" + name + "\"?",
            slot === 5 ? "After this you can no longer switch between computers by touch." : "This cannot be undone. You will need to enroll it again.",
            "Delete", function(yes) {
                if (!yes) return
                busy = true
                win.gate("Delete \"" + name + "\"", "Verify with an enrolled finger", "fp_delete", { slot: slot }, function(ok, value) {
                    busy = false
                    if (ok) {
                        win.toast("Deleted")
                        Rpc.local("gui_forget", { slot: slot })
                        load()
                    } else win.toast(Rpc.friendly(value))
                })
            }, true)
    }

    function test() {
        if (busy) return
        busy = true
        win.gate("Test Fingerprint", "Touch the sensor with an enrolled finger", "fp_verify", {}, function(ok, value) {
            busy = false
            win.toast(!ok ? Rpc.friendly(value) : value ? "Fingerprint matched" : "No match")
        })
    }

    function rename(slot, text) {
        const r = Rpc.local("gui_rename", { slot: slot, text: text })
        if (r.error) win.toast("Could not save the name: " + r.error)
        const copy = names.slice()
        copy[slot] = r.name
        names = copy
        return r.name
    }

    ColumnLayout {
        anchors.centerIn: parent
        visible: page.view === "loading"
        spacing: 12
        BusyIndicator { Layout.alignment: Qt.AlignHCenter; running: parent.visible }
        Txt { text: "Fetching fingerprint info from device..." }
    }

    ColumnLayout {
        anchors.centerIn: parent
        visible: page.view === "disconnected"
        spacing: 10
        Icon { Layout.alignment: Qt.AlignHCenter; name: "bluetooth-off"; size: 64; color: Theme.textSecondary }
        Txt { Layout.alignment: Qt.AlignHCenter; text: "Device not connected"; strong: true; font.pixelSize: 22 }
        Txt { Layout.alignment: Qt.AlignHCenter; text: "Connect the device to manage fingerprints."; dim: true }
    }

    PageScroll {
        anchors.fill: parent
        visible: page.view === "content"

        Group {
            title: "Fingerprints"
            description: "Touch the sensor to unlock and authorize sudo."
            boxed: false
            headerActions: [
                Btn { visible: page.hostsSupported && !page.info.switch; text: "Add switch fingerprint"; enabled: page.free; onClicked: page.add(5) },
                Btn { text: "Test"; enabled: page.free && page.info.any; onClicked: page.test() },
                Btn { kind: "flat"; iconName: "refresh"; implicitWidth: 34; enabled: !page.busy && !page.loading; onClicked: page.load() }
            ]

            Flow {
                Layout.fillWidth: true
                spacing: 12

                Repeater {
                    model: page.info.auth.concat(page.info.switch ? [5] : [])
                    Card {
                        id: card
                        required property int modelData
                        readonly property bool isSwitch: modelData === 5
                        property bool editing: false
                        width: 176
                        spacing: 8
                        HoverHandler { id: hover }
                        Icon { Layout.alignment: Qt.AlignHCenter; name: "fingerprint"; size: 40; color: Theme.accent }
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 30
                            Txt {
                                anchors.centerIn: parent
                                width: parent.width
                                visible: !card.editing
                                text: page.nameOf(card.modelData) || ""
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                wrapMode: Text.NoWrap
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !card.isSwitch
                                    onClicked: { card.editing = true; edit.text = page.nameOf(card.modelData); edit.forceActiveFocus(); edit.selectAll() }
                                }
                            }
                            TextField {
                                id: edit
                                anchors.fill: parent
                                visible: card.editing
                                horizontalAlignment: Text.AlignHCenter
                                onAccepted: { page.rename(card.modelData, text); card.editing = false }
                                Keys.onEscapePressed: card.editing = false
                                onActiveFocusChanged: if (!activeFocus) card.editing = false
                            }
                        }
                        Txt {
                            Layout.fillWidth: true
                            visible: card.isSwitch
                            text: "This finger only switches hosts — it never unlocks or authenticates"
                            small: true
                            dim: true
                            horizontalAlignment: Text.AlignHCenter
                        }
                        Btn {
                            visible: hover.hovered
                            Layout.alignment: Qt.AlignHCenter
                            kind: "danger"
                            iconName: "trash"
                            text: "Delete"
                            enabled: page.free
                            onClicked: page.remove(card.modelData)
                        }
                    }
                }

                Btn {
                    width: 176
                    height: 150
                    kind: "flat"
                    enabled: page.free && page.info.first_free !== null
                    onClicked: page.add(page.info.first_free)
                    contentItem: ColumnLayout {
                        spacing: 6
                        Icon { Layout.alignment: Qt.AlignHCenter; name: "add"; size: 40; color: Theme.textPrimary }
                        Txt { Layout.alignment: Qt.AlignHCenter; text: "Add Fingerprint" }
                    }
                    background: Rectangle { radius: Theme.radiusMedium; color: "transparent"; border.color: Theme.border; border.width: 1 }
                }
            }
        }
    }
}
