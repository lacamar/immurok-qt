import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

PageScroll {
    id: page
    property var win
    property bool active: false
    property bool busy: false
    property bool loadedOnce: false
    property var snapshot: null

    function load() {
        if (busy) return
        busy = true
        Rpc.call("pam_snapshot", {}, function(ok, value) {
            busy = false
            if (ok) snapshot = value
        })
    }

    onActiveChanged: if (active && !loadedOnce) { loadedOnce = true; load() }

    function run(action, services) {
        if (busy) return
        busy = true
        Rpc.call("pam_run", { action: action, services: services }, function(ok, value) {
            busy = false
            if (ok) {
                for (const t of value.toasts) win.toast(t)
                if (value.dialog) win.notice(value.dialog.title, value.dialog.body)
            }
            load()
        })
    }

    function installed(service) {
        if (snapshot === null) return null
        const s = snapshot.services.find(function(x) { return x.service === service })
        return s ? s.installed : null
    }

    Group {
        title: "Daemon"
        SettingRow {
            title: "Isolation"
            subtitle: page.snapshot === null ? "Checking…"
                : page.snapshot.isolated === true ? "Isolated daemon — running as its own system user"
                : page.snapshot.isolated === false ? "NOT isolated — the daemon runs as your user; any of your processes can pass sudo. Run `make install`."
                : "Isolation unknown — daemon not reachable"
            subtitleTone: page.snapshot === null ? Theme.textSecondary
                : page.snapshot.isolated === true ? Theme.success
                : page.snapshot.isolated === false ? Theme.danger : Theme.textSecondary
            Chip {
                text: page.snapshot === null ? "" : page.snapshot.isolated === true ? "Isolated" : page.snapshot.isolated === false ? "Not isolated" : "Unknown"
                tone: page.snapshot === null ? "" : page.snapshot.isolated === true ? "success" : page.snapshot.isolated === false ? "danger" : "warning"
            }
        }
    }

    Group {
        title: "PAM services"
        description: "Installing or removing needs administrator authorization — polkit will prompt."
        headerActions: [
            Btn {
                visible: page.snapshot !== null && page.snapshot.to_repair.length > 0
                text: "Repair"
                kind: "accent"
                enabled: !page.busy
                onClicked: page.run("add", page.snapshot.to_repair)
            },
            Btn { kind: "flat"; iconName: "refresh"; implicitWidth: 34; enabled: !page.busy; onClicked: page.load() }
        ]

        Repeater {
            model: page.snapshot === null ? [] : page.snapshot.services
            SettingRow {
                id: row
                required property var modelData
                title: modelData.label
                subtitle: modelData.path
                Chip { text: row.modelData.installed ? "Installed" : "Not installed"; tone: row.modelData.installed ? "success" : "" }
                Btn {
                    text: row.modelData.installed ? "Remove" : "Install"
                    enabled: !page.busy
                    onClicked: page.run(row.modelData.installed ? "remove" : "add", [row.modelData.service])
                }
            }
        }
    }

    Group {
        title: "Lock screen"
        description: "A touch unlocks the noctalia lock screen through logind, or through this PAM service."
        SettingRow {
            id: lockRow
            readonly property var lock: page.snapshot === null ? null : page.snapshot.lock_screen
            title: lock === null ? "noctalia" : "noctalia — " + lock.service
            subtitle: lock === null ? "Checking…"
                : !lock.exists ? lock.path + " does not exist"
                : lock.present ? lock.path + " includes pam_immurok"
                : lock.touch_unlock ? "A touch unlocks through logind (Features → Unlock screen)"
                : "Turn on Unlock screen in Features to unlock with a touch"
            readonly property bool active: lock !== null && (lock.present || lock.touch_unlock)
            subtitleTone: lock === null ? Theme.textSecondary : active ? Theme.success : Theme.warning
            Chip {
                text: lockRow.lock === null ? "" : lockRow.active ? "Active" : "Off"
                tone: lockRow.lock === null ? "" : lockRow.active ? "success" : "warning"
            }
        }
    }
}
