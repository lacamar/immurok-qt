import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

PageScroll {
    id: page
    property var win
    property bool active: false
    property var entries: []
    property var capacity: ({ otp: 128, api: 50, ssh: 32 })
    property var previousConnected: undefined
    property string shownId: ""
    property string shownCode: ""
    readonly property bool connected: win !== null && win.connected
    readonly property var categories: [
        { id: "otp", label: "OTP", first: ["Add your first OTP entry", "Generates a 6-digit code after you touch the device"], primary: "Get code" },
        { id: "api", label: "API", first: ["Add your first API key", "Shows the stored value after you touch the device"], primary: "Show" },
        { id: "ssh", label: "SSH", first: ["Add your first SSH key", "Public key can be copied; signing goes through the SSH agent"], primary: "Copy public key" }
    ]

    function of(cat) {
        return entries.filter(function(e) { return e.category === cat })
    }

    function reload() {
        Rpc.call("keys_list", {}, function(ok, value) {
            if (!ok) return
            entries = value.entries
            capacity = value.capacity
        })
    }

    function clearCode() {
        shownId = ""
        shownCode = ""
        clearTimer.stop()
    }

    onActiveChanged: {
        if (active) reload()
        else clearCode()
    }

    onConnectedChanged: {
        const changed = Rpc.local("cache_changed", { previous: previousConnected === undefined ? null : previousConnected, now: connected })
        previousConnected = connected
        if (changed) reload()
    }

    Component.onCompleted: reload()

    Timer { id: clearTimer; interval: 30000; onTriggered: page.clearCode() }
    Timer { id: reloadSoon; interval: 500; onTriggered: page.reload() }

    function openAdd(cat) {
        if (!connected) { win.toast("Device not connected"); return }
        win.keyAdd(cat.id, function(name) {
            win.toast(cat.label + " '" + name + "' added")
            reloadSoon.start()
        })
    }

    function primary(cat, entry) {
        if (cat.id === "ssh") {
            Util.copy(entry.line)
            win.toast("Public key copied")
            return
        }
        busyId = cat.id + entry.index
        Rpc.call("key_get", { category: cat.id, name: entry.name }, function(ok, value) {
            busyId = ""
            if (!ok) { win.toast("Read failed: " + value, 5); return }
            if (cat.id === "otp") {
                shownId = cat.id + entry.index
                shownCode = value
                clearTimer.restart()
            } else {
                win.toast(entry.name + ": " + value, 30)
            }
        })
    }

    property string busyId: ""

    function remove(cat, entry) {
        win.confirm("Delete " + cat.label + " \"" + entry.name + "\"?", "This requires a touch on the device and cannot be undone.", "Delete", function(yes) {
            if (!yes) return
            win.toast("Touch the device to confirm deletion…", 30)
            Rpc.call("key_delete", { category: cat.id, index: entry.index }, function(ok, value) {
                if (ok) { win.toast("Deleted"); reloadSoon.start() }
                else win.toast("Delete failed: " + value, 5)
            })
        }, true)
    }

    Repeater {
        model: page.categories
        Group {
            id: group
            required property var modelData
            readonly property var items: page.of(modelData.id)
            readonly property bool full: items.length >= page.capacity[modelData.id]
            title: modelData.label + " (" + items.length + "/" + page.capacity[modelData.id] + ")"

            headerActions: [
                Btn {
                    kind: "flat"
                    iconName: "add"
                    implicitWidth: 34
                    enabled: page.connected && !group.full
                    ToolTip.visible: hovered
                    ToolTip.text: !page.connected ? "Device not connected" : group.full ? "Keystore full — delete an entry first" : "Add " + group.modelData.label + " entry"
                    onClicked: page.openAdd(group.modelData)
                }
            ]

            SettingRow {
                visible: group.items.length === 0
                clickable: true
                onActivated: page.openAdd(group.modelData)
                title: group.modelData.first[0]
                subtitle: group.modelData.first[1]
                prefix: [ Icon { name: "add"; size: 18 } ]
            }

            Repeater {
                model: group.items
                SettingRow {
                    id: row
                    required property var modelData
                    readonly property string rowId: group.modelData.id + modelData.index
                    readonly property bool showing: page.shownId === rowId
                    title: modelData.name
                    subtitle: showing ? Util.prettyCode(page.shownCode)
                        : group.modelData.id === "otp" ? modelData.service
                        : group.modelData.id === "ssh" ? "ecdsa-sha2-nistp256" : ""
                    subtitleMono: showing
                    subtitleSize: showing ? 22 : 12
                    subtitleBold: showing
                    subtitleTone: showing ? Theme.fg : Theme.dim
                    Btn { visible: row.showing; kind: "flat"; iconName: "copy"; implicitWidth: 34; onClicked: { Util.copy(page.shownCode); page.win.toast("Code copied", 2) } }
                    Btn {
                        text: page.busyId === row.rowId ? "Touch the device…" : group.modelData.primary
                        enabled: page.busyId === ""
                        onClicked: page.primary(group.modelData, row.modelData)
                    }
                    Btn { kind: "flat"; iconName: "trash"; implicitWidth: 34; onClicked: page.remove(group.modelData, row.modelData) }
                }
            }
        }
    }
}
