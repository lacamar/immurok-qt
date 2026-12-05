import QtQuick
import QtQuick.Layouts

Group {
    id: fw
    property var win
    property bool active: false
    property string phase: "idle"
    property string device: "-"
    property bool outdated: false
    property string plan: ""
    property string notes: ""
    property string stage: ""
    property real fraction: 0
    property string message: ""
    property string errorText: ""
    title: "Firmware"

    readonly property string statusTitle: {
        const base = phase === "uptodate" ? "Up to date"
            : phase === "ready" ? plan
            : phase === "updating" ? stage
            : phase === "success" ? "Update complete — device is now on " + device + "."
            : phase === "failed" ? "Could not check: " + errorText : "Checking for updates…"
        return outdated && phase !== "updating"
            ? "Firmware outdated (old signing era) — update to keep unlocking and key operations working. " + base
            : base
    }

    onActiveChanged: if (active && (phase === "idle" || phase === "success" || phase === "failed")) check(false)

    function check(force) {
        if (phase === "checking" || phase === "updating") return
        phase = "checking"
        Rpc.call("fw_check", { force: force }, function(ok, value) {
            if (!ok) {
                device = "-"
                outdated = false
                errorText = String(value)
                phase = "failed"
                return
            }
            device = value.device
            outdated = value.outdated
            if (value.update) {
                plan = value.plan
                notes = value.notes || ""
                phase = "ready"
            } else {
                phase = "uptodate"
            }
        })
    }

    function update() {
        phase = "updating"
        stage = "Starting…"
        fraction = 0
        Rpc.stream("fw_update", {}, function(ev) {
            stage = ev.hops > 1 ? "hop " + ev.hop + "/" + ev.hops + ": " + ev.stage : ev.stage
            fraction = ev.fraction
        }, function(ok, value) {
            if (ok) {
                device = value.version
                outdated = value.outdated
                win.toast("Firmware updated")
                phase = "success"
            } else {
                errorText = String(value)
                phase = "failed"
            }
        })
    }

    headerActions: [
        Btn {
            kind: "flat"
            iconName: "refresh"
            implicitWidth: 34
            enabled: fw.phase === "uptodate" || fw.phase === "ready" || fw.phase === "success" || fw.phase === "failed"
            onClicked: fw.check(true)
        }
    ]

    SettingRow {
        title: "Version"
        subtitle: fw.device
        Btn { visible: fw.phase === "ready"; text: "Update"; kind: "accent"; onClicked: fw.update() }
    }
    SettingRow {
        title: fw.statusTitle
        subtitle: fw.phase === "ready" ? fw.notes : ""
        titleTone: fw.outdated ? Theme.danger : Theme.textPrimary
    }
    ColumnLayout {
        visible: fw.phase === "updating"
        Layout.fillWidth: true
        Layout.margins: 14
        spacing: 6
        Bar { Layout.fillWidth: true; implicitHeight: 18; fraction: fw.fraction; label: Math.round(fw.fraction * 100) + " %" }
        Txt { text: "Do not power off the device."; tone: Theme.danger; small: true }
    }
}
