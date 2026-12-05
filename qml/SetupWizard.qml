import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

AppWindow {
    id: wiz
    objectName: "setup"
    title: "immurok Setup"
    width: 720
    height: 540

    readonly property var meta: ({
        welcome: { title: "Welcome", icon: "home" },
        install: { title: "Install Check", icon: "extension" },
        bluetooth: { title: "Bluetooth", icon: "bluetooth" },
        link: { title: "Link This Computer", icon: "link" },
        fingerprint: { title: "Add Fingerprint", icon: "fingerprint" },
        finish: { title: "Done", icon: "check" }
    })
    readonly property var order: ["welcome", "install", "bluetooth", "link", "fingerprint", "finish"]

    property var snap: ({ daemon_ok: false, daemon_err: "", connected: false, link_up: false, device_name: "", paired: false, device_unpaired: false, fp: null, pam_to_repair: [] })
    property var derived: Rpc.local("wizard_derive", snap)
    property var steps: ["welcome"]
    property int current: 0
    property bool paused: false
    property bool busy: false
    property bool probing: false
    property bool fpProbing: false
    readonly property string step: steps[current]
    readonly property int fingerprints: derived.fingerprints
    readonly property bool linked: derived.linked
    readonly property bool ready: snap.connected && linked

    signal actionRequested(string name)

    Shortcut { sequences: ["Ctrl+Q"]; onActivated: wiz.actionRequested("quit") }

    function setSnap(next, initial) {
        if (!initial) next.fp = next.connected ? snap.fp : null
        snap = next
        derived = Rpc.local("wizard_derive", next)
        if (initial) {
            steps = derived.steps
            current = derived.initial
        } else maybeAdvance()
    }

    function begin(forceStep) {
        if (visible) { raise(); requestActivate(); return }
        Rpc.call("wizard_probe", {}, function(ok, snapshot) {
            if (!ok) return
            const finish = function(fp) {
                snapshot.fp = fp
                wiz.setSnap(snapshot, true)
                if (forceStep) {
                    wiz.steps = wiz.order
                    wiz.current = wiz.order.indexOf(forceStep)
                    wiz.paused = true
                } else wiz.paused = false
                wiz.visible = true
                wiz.raise()
                wiz.requestActivate()
            }
            if (snapshot.connected) Rpc.call("wizard_fp", {}, function(ok2, bitmap) { finish(ok2 ? bitmap : null) })
            else finish(null)
        })
    }

    function refresh() {
        if (probing || previewMode) return
        probing = true
        Rpc.call("wizard_probe", {}, function(ok, snapshot) {
            probing = false
            if (ok) wiz.setSnap(snapshot, false)
            wiz.refreshFp()
        })
    }

    function refreshFp() {
        if (!snap.connected || snap.fp !== null || fpProbing) return
        fpProbing = true
        Rpc.call("wizard_fp", {}, function(ok, bitmap) {
            fpProbing = false
            if (!ok || bitmap === null || !wiz.snap.connected) return
            const next = JSON.parse(JSON.stringify(wiz.snap))
            next.fp = bitmap
            wiz.snap = next
            wiz.derived = Rpc.local("wizard_derive", next)
            wiz.maybeAdvance()
        })
    }

    function maybeAdvance() {
        if (paused || busy || previewMode) return
        if (step === "welcome" || step === "finish") return
        if (derived.complete[step]) goTo(current + 1)
    }

    function goTo(i) {
        if (i < 0 || i >= steps.length) return
        current = i
    }

    function onNext() {
        if (step === "finish") { finishAndClose(); return }
        paused = false
        goTo(current + 1)
    }

    function finishAndClose() {
        if (!previewMode) {
            const r = Rpc.local("gui_complete")
            if (r.error) toast("Could not save settings: " + r.error)
        }
        close()
    }

    function installHooks() {
        if (busy || snap.pam_to_repair.length === 0) return
        busy = true
        Rpc.call("pam_run", { action: "add", services: snap.pam_to_repair }, function(ok, value) {
            busy = false
            toast(value.ok ? "PAM hooks installed" : value.message)
            refresh()
        })
    }

    function link() {
        if (busy) return
        busy = true
        linkGuide(function(ok) {
            toast(ok ? "Linked" : "Linking failed")
            const next = JSON.parse(JSON.stringify(wiz.snap))
            next.fp = null
            wiz.snap = next
            busy = false
            refresh()
        })
    }

    function enrollNow() {
        if (busy) return
        const info = snap.fp === null ? null : Rpc.local("fp_slots", { bitmap: snap.fp })
        if (info === null || info.first_free === null) { toast("No free fingerprint slot"); return }
        const slot = info.first_free
        const go = function() {
            enroll(slot, function(outcome) {
                if (outcome === "enrolled") toast("Fingerprint enrolled successfully!")
                const next = JSON.parse(JSON.stringify(wiz.snap))
                next.fp = null
                wiz.snap = next
                busy = false
                refresh()
            })
        }
        busy = true
        if (info.any) {
            confirm("Add a New Fingerprint",
                "The device first asks you to verify with an already-enrolled finger. After that, switch to the NEW finger.",
                "Start", function(yes) { if (yes) go(); else busy = false })
        } else go()
    }

    function openBluetooth() {
        Rpc.call("open_bluetooth", {}, function(ok, value) {
            if (!ok) toast(value + ". Open your desktop's Bluetooth settings and connect \"immurok IK-1\".")
        })
    }

    Timer { interval: 1000; repeat: true; running: wiz.visible && !wiz.previewMode; onTriggered: wiz.refresh() }

    component PageFrame: ColumnLayout {
        id: frame
        property string stepName
        property string heading
        default property alias body: bodyBox.data
        spacing: 16
        Icon { Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 24; name: wiz.meta[frame.stepName].icon; size: 40; color: Theme.accent }
        Txt { Layout.alignment: Qt.AlignHCenter; text: frame.heading; strong: true; font.pixelSize: 24 }
        ColumnLayout { id: bodyBox; Layout.fillWidth: true; Layout.leftMargin: 32; Layout.rightMargin: 32; spacing: 14 }
        Item { Layout.fillHeight: true }
    }

    component Body: Txt {
        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: 460
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            ColumnLayout {
                Layout.preferredWidth: 256
                Layout.maximumWidth: 256
                Layout.minimumWidth: 236
                Layout.fillHeight: true
                spacing: 0
                Image { Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 18; source: "qrc:/qt/qml/com/immurok/settings/data/com.immurok.Settings.png"; sourceSize.width: 56; sourceSize.height: 56; width: 56; height: 56 }
                Txt { Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 6; Layout.bottomMargin: 12; text: "immurok"; strong: true; font.pixelSize: 18 }
                Repeater {
                    model: wiz.steps
                    Rectangle {
                        id: stepRow
                        required property int index
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.leftMargin: 8
                        Layout.rightMargin: 8
                        implicitHeight: 38
                        radius: 8
                        color: wiz.current === index ? Theme.accentSoft : "transparent"
                        TapHandler { onTapped: { if (stepRow.index !== wiz.current) { wiz.paused = true; wiz.goTo(stepRow.index) } } }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10
                            Icon { name: wiz.meta[stepRow.modelData].icon; size: 16 }
                            Txt { Layout.fillWidth: true; text: wiz.meta[stepRow.modelData].title; wrapMode: Text.NoWrap; elide: Text.ElideRight }
                            Icon {
                                visible: stepRow.modelData !== "welcome" && stepRow.modelData !== "finish" && wiz.derived.complete[stepRow.modelData] === true
                                name: "check"
                                size: 14
                                color: Theme.success
                            }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }

            Rectangle { Layout.fillHeight: true; width: 1; color: Theme.border }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: wiz.order.indexOf(wiz.step)

                PageFrame {
                    stepName: "welcome"
                    heading: "Welcome to immurok"
                    ColumnLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8
                        Repeater {
                            model: [["lock", "Unlock the screen"], ["terminal", "Authorize sudo"], ["shield", "Authorize system prompts (polkit)"]]
                            RowLayout {
                                required property var modelData
                                spacing: 10
                                Icon { name: modelData[0]; size: 18; color: Theme.textSecondary }
                                Txt { text: modelData[1] }
                            }
                        }
                    }
                    HintCard { text: "You'll need your immurok fingerprint device (charged). Keep it near this computer throughout setup." }
                    Txt { Layout.alignment: Qt.AlignHCenter; text: "Takes about 3 minutes — click \"Later\" to exit anytime."; small: true; dim: true }
                }

                PageFrame {
                    stepName: "install"
                    heading: "Install Check"
                    ColumnLayout {
                        visible: !wiz.snap.daemon_ok
                        Layout.fillWidth: true
                        spacing: 10
                        Txt { Layout.alignment: Qt.AlignHCenter; text: "The immurok daemon is not running"; strong: true; tone: Theme.danger }
                        Txt { Layout.alignment: Qt.AlignHCenter; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: wiz.snap.daemon_err; small: true; dim: true }
                        TextEdit { Layout.alignment: Qt.AlignHCenter; readOnly: true; selectByMouse: true; text: "sudo systemctl start immurok-daemon"; color: Theme.textPrimary; font.family: Theme.mono }
                    }
                    ColumnLayout {
                        visible: wiz.snap.daemon_ok
                        Layout.fillWidth: true
                        spacing: 14
                        Body { visible: wiz.snap.pam_to_repair.length > 0; text: "sudo and system authorization go through PAM. The package leaves /etc/pam.d alone, so the hooks are enabled here. Installing needs administrator authorization — polkit will prompt." }
                        Btn { visible: wiz.snap.pam_to_repair.length > 0; Layout.alignment: Qt.AlignHCenter; text: "Install PAM Hooks"; kind: "pill"; enabled: !wiz.busy; onClicked: wiz.installHooks() }
                        StatusLine { kind: wiz.snap.pam_to_repair.length === 0 ? "done" : "hidden"; text: "PAM hooks installed" }
                    }
                }

                PageFrame {
                    stepName: "bluetooth"
                    heading: "Connect over Bluetooth"
                    ColumnLayout {
                        visible: !wiz.snap.connected
                        Layout.fillWidth: true
                        spacing: 14
                        Illustration { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 340; Layout.preferredHeight: 190; scene: "bluetooth"; animated: wiz.visible && wiz.step === "bluetooth" }
                        Btn { Layout.alignment: Qt.AlignHCenter; text: "Open Bluetooth Settings"; kind: "pill"; onClicked: wiz.openBluetooth() }
                        StatusLine {
                            kind: !wiz.snap.daemon_ok ? "error" : "waiting"
                            text: !wiz.snap.daemon_ok ? "The immurok daemon is not running"
                                : wiz.snap.link_up ? "Bluetooth connected — the device is starting up…" : "Waiting for the Bluetooth connection…"
                        }
                    }
                    StatusLine {
                        kind: wiz.snap.connected ? "done" : "hidden"
                        text: "Bluetooth connected: " + (wiz.snap.device_name === "" ? "immurok" : wiz.snap.device_name)
                    }
                }

                PageFrame {
                    stepName: "link"
                    heading: "Link This Computer"
                    Body { text: "Linking is different from the Bluetooth connection you just made: it creates an encrypted channel between the app and the device, so only this computer can use it. You'll press the button on the device once to confirm." }
                    Btn { visible: !wiz.linked; Layout.alignment: Qt.AlignHCenter; text: "Link This Computer"; kind: "pill"; enabled: wiz.snap.connected && !wiz.busy; onClicked: wiz.link() }
                    StatusLine {
                        kind: wiz.linked ? "done" : wiz.snap.device_unpaired ? "error" : wiz.snap.connected ? "hidden" : "waiting"
                        text: wiz.linked ? "Linked" : wiz.snap.device_unpaired ? "The device no longer knows this computer. Link it again." : "Waiting for the Bluetooth connection first"
                    }
                }

                PageFrame {
                    stepName: "fingerprint"
                    heading: "Add Your Fingerprint"
                    Body { text: "Just like Touch ID: repeatedly lift and rest your finger on the sensor, following the arrows to adjust the angle until the progress completes." }
                    Btn { visible: wiz.fingerprints === 0; Layout.alignment: Qt.AlignHCenter; text: "Start Enrollment"; kind: "pill"; enabled: wiz.ready && wiz.snap.fp !== null && !wiz.busy; onClicked: wiz.enrollNow() }
                    StatusLine {
                        kind: wiz.fingerprints > 0 ? "done" : !wiz.ready ? "waiting" : wiz.snap.fp === null ? "waiting" : "hidden"
                        text: wiz.fingerprints > 0 ? wiz.fingerprints + " fingerprint(s) enrolled" : !wiz.ready ? "Link this computer first" : "Reading fingerprints from the device…"
                    }
                    HintCard { text: "Enroll the finger you use most (index finger or thumb). You can add more later on the Fingerprints page." }
                }

                PageFrame {
                    stepName: "finish"
                    heading: "Setup Complete"
                    ColumnLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8
                        Repeater {
                            model: [
                                { ok: wiz.snap.connected, yes: "Bluetooth connected", no: "Bluetooth not connected" },
                                { ok: wiz.linked, yes: "Linked to this computer", no: "Not linked" },
                                { ok: wiz.fingerprints > 0, yes: wiz.fingerprints + " fingerprint(s) enrolled", no: "No fingerprint enrolled" },
                                { ok: wiz.derived.complete.install === true, yes: "PAM hooks installed", no: "PAM hooks not installed" }
                            ]
                            RowLayout {
                                required property var modelData
                                spacing: 8
                                Icon { name: modelData.ok ? "check" : "close"; size: 16; color: modelData.ok ? Theme.success : Theme.danger }
                                Txt { text: modelData.ok ? modelData.yes : modelData.no }
                            }
                        }
                    }
                    HintCard { text: "Turn on sudo, system authorization and screen unlock on the Features page. immurok keeps running in the background; closing its window does not quit it." }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 14
            Layout.leftMargin: 18
            Layout.rightMargin: 18
            spacing: 8
            Btn { visible: wiz.step !== "finish"; kind: "flat"; text: "Later"; onClicked: wiz.finishAndClose() }
            Item { Layout.fillWidth: true }
            Btn { visible: wiz.current > 0; text: "Back"; onClicked: { wiz.paused = true; wiz.goTo(wiz.current - 1) } }
            Btn {
                id: next
                kind: "accent"
                readonly property bool complete: wiz.derived.complete[wiz.step] === true
                readonly property bool skippable: wiz.derived.skippable[wiz.step] === true
                text: wiz.step === "finish" ? "Done" : (wiz.step === "welcome" || complete) ? "Next" : skippable ? "Skip This Step" : "Next"
                enabled: wiz.step === "welcome" || wiz.step === "finish" || ((complete || skippable) && !wiz.busy)
                onClicked: wiz.onNext()
            }
        }
    }
}
