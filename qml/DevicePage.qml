import QtQuick
import QtQuick.Layouts

PageScroll {
    id: page
    property var win
    property bool active: false
    property bool busy: false
    property var view: computeView()
    property alias firmware: firmwareGroup
    readonly property string emptyHint: "To fill this slot, open immurok on that computer and click \"Link This Computer\"."
    readonly property string foreignHint: "Linked to another computer. Link this computer first to manage this slot."

    Connections {
        target: page.win
        function onDevChanged() { if (!page.busy) page.view = page.computeView() }
    }

    function simple(label, action) {
        return { mode: "simple", label: label, action: action, hint: "" }
    }

    function computeView() {
        const d = win ? win.dev : null
        if (d === null || d === undefined) return simple("Connecting to daemon…", "")
        if (d.down) return simple("Daemon unavailable.", "")
        const paired = d.paired, slots = d.slots
        if (!d.status.connected) return simple("Device not connected. Link status will appear once connected.", paired ? "unpair" : "")
        const linkAction = paired ? "unpair" : "pair"
        if (!slots) return simple("Host status unavailable.", linkAction)
        if (!slots.supported) return simple("This firmware does not support two hosts.", linkAction)
        if (paired && (slots.mine === null || slots.mine === undefined)) {
            return simple("Could not verify which host slot belongs to this computer.", "unpair")
        }
        const target = slots.mine !== null && slots.mine !== undefined ? slots.mine : slots.active
        const cards = [1, 2].map(function(n) {
            const bound = n === 1 ? slots.slot1 : slots.slot2
            const mine = n === target
            let action = ""
            let hint = ""
            if (mine) action = bound ? "unpair" : "pair"
            else if (bound) { if (paired) action = "unbind"; else hint = foreignHint }
            else hint = emptyHint
            return { n: n, bound: bound, thisComputer: slots.mine === n, action: action, hint: hint }
        })
        return {
            mode: "cards",
            cards: cards,
            hint: slots.slot1 && slots.slot2
                ? "Both host slots are in use. To swap one out, unlink it on that computer first."
                : "This device can be linked to up to two computers. Touch the switch fingerprint to move between them."
        }
    }

    function setBusy(on) {
        busy = on
        if (!on) view = computeView()
    }

    function run(action, n) {
        if (busy) return
        if (action === "unpair") {
            const prompt = win.dev.unlink
            win.confirm("Unlink from this computer?", prompt.message,
                "Unlink", function(yes) {
                    if (!yes) return
                    if (win.dev.unlink.message !== prompt.message) return run(action, n)
                    setBusy(true)
                    Rpc.call("unlink", {}, function(ok, value) {
                        win.toast(ok ? value : "Unlink failed: " + Rpc.friendly(value), ok && value === "Unlinked" ? 3 : 8)
                        setBusy(false)
                    })
                }, prompt.danger)
        } else if (action === "pair") {
            setBusy(true)
            win.linkGuide(function(ok) {
                win.toast(ok ? "Linked" : "Linking failed")
                setBusy(false)
            })
        } else if (action === "unbind") {
            win.confirm("Unlink Host " + n + "?",
                "That computer will no longer be able to authenticate with this device until it links again. Requires one touch of an enrolled finger.",
                "Unlink", function(yes) {
                    if (!yes) return
                    setBusy(true)
                    win.gate("Unlink Host " + n, "Touch an enrolled finger on the device to confirm unlinking the other host.", "unbind", { n: n }, function(ok, value) {
                        win.toast(ok ? "Host " + n + " unlinked" : "Unlink failed: " + Rpc.friendly(value))
                        setBusy(false)
                    })
                })
        }
    }

    function actionLabel(action) {
        return action === "pair" ? "Link This Computer" : "Unlink"
    }

    Group {
        title: "Two Hosts"
        boxed: false

        Item {
            Layout.fillWidth: true
            implicitHeight: hostsBody.implicitHeight

            ColumnLayout {
                id: hostsBody
                width: parent.width
                spacing: 8

                ColumnLayout {
                    visible: page.view.mode === "simple"
                    Layout.fillWidth: true
                    spacing: 8
                    Txt { Layout.fillWidth: true; text: page.view.label || ""; dim: true }
                    Btn {
                        visible: page.view.mode === "simple" && page.view.action !== ""
                        text: page.actionLabel(page.view.action)
                        enabled: !page.busy
                        onClicked: page.run(page.view.action, 0)
                    }
                }

                RowLayout {
                    visible: page.view.mode === "cards"
                    Layout.fillWidth: true
                    spacing: 12
                    Repeater {
                        model: page.view.mode === "cards" ? page.view.cards : []
                        Card {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            spacing: 6
                            Icon { Layout.alignment: Qt.AlignHCenter; name: "computer"; size: 36; color: modelData.bound ? Theme.accent : Theme.textPrimary }
                            Txt { Layout.alignment: Qt.AlignHCenter; text: "Host " + modelData.n; strong: true; font.pixelSize: 16 }
                            Txt { Layout.alignment: Qt.AlignHCenter; visible: modelData.thisComputer; text: "This computer"; small: true; tone: Theme.accent }
                            Chip { Layout.alignment: Qt.AlignHCenter; text: modelData.bound ? "Linked" : "Not linked"; tone: modelData.bound ? "success" : "" }
                            Btn {
                                Layout.alignment: Qt.AlignHCenter
                                visible: modelData.action !== ""
                                text: page.actionLabel(modelData.action)
                                enabled: !page.busy
                                onClicked: page.run(modelData.action, modelData.n)
                            }
                            Txt {
                                Layout.fillWidth: true
                                visible: modelData.hint !== ""
                                text: modelData.hint
                                small: true
                                dim: true
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }
                }

                Txt { Layout.fillWidth: true; visible: page.view.mode === "cards"; text: page.view.hint || ""; small: true; dim: true }
            }
        }
    }

    FirmwareGroup { id: firmwareGroup; win: page.win; active: page.active }
}
