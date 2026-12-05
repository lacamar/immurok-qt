import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

PageScroll {
    id: page
    property var win
    readonly property bool available: win !== null && win.dev !== null && !win.dev.down && win.dev.settings !== null
    readonly property var features: [
        { key: "sudo", title: "sudo with fingerprint", subtitle: "Touch the device instead of typing your password for sudo" },
        { key: "polkit", title: "System authorization (polkit)", subtitle: "Touch the device for graphical authorization prompts" },
        { key: "screen", title: "Unlock screen", subtitle: "Touch the device to unlock the lock screen" },
        { key: "lock", title: "Long-press to lock", subtitle: "Long-press the sensor to lock the screen" },
        { key: "ssh", title: "SSH agent takeover", subtitle: "Let ssh use the keys on the device" }
    ]
    enabled: win !== null && win.dev !== null && !win.dev.down
    property bool inFlight: false

    Group {
        title: "Features"
        description: "Each toggle takes effect immediately."

        Repeater {
            model: page.features
            SettingRow {
                id: row
                required property var modelData
                title: modelData.title
                subtitle: modelData.subtitle
                Toggle {
                    id: toggle
                    label: row.modelData.title
                    Binding on checked {
                        value: page.available && page.win.dev.settings[row.modelData.key] === true
                        restoreMode: Binding.RestoreNone
                    }
                    onToggled: {
                        const wanted = checked
                        if (page.inFlight) { checked = !wanted; return }
                        page.inFlight = true
                        Rpc.call("set_setting", { key: row.modelData.key, on: wanted }, function(ok, value) {
                            page.inFlight = false
                            if (!ok) {
                                page.win.toast("Failed to save setting: " + value)
                                toggle.checked = !wanted
                            }
                        })
                    }
                }
            }
        }
    }
}
