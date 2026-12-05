import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Modal {
    id: modal
    property bool secondHost: false
    property string progress: "IDLE"
    property bool inFlight: false
    property bool working: false
    property string footer: ""
    property string failure: ""
    property var callback: null
    property bool stopped: true
    dismissible: false
    cardWidth: 420

    readonly property string fpState: progress === "FAILED" ? "pending" : (secondHost && (progress === "IDLE" || progress === "WAIT_FP")) ? "active" : "done"
    readonly property string buttonState: progress === "FAILED" ? "pending"
        : (progress === "WAIT_BUTTON" || (progress === "IDLE" && !secondHost)) ? "active"
        : (progress === "ECDH" || progress === "DONE") ? "done" : "pending"
    readonly property string scene: (secondHost && (progress === "IDLE" || progress === "WAIT_FP")) ? "touch" : "press"
    readonly property bool animatedScene: progress === "IDLE" || progress === "WAIT_FP" || progress === "WAIT_BUTTON"

    readonly property string idleFooter: "To stop: long-press the device button, or do nothing and it cancels after 30 seconds."

    function begin(secondHost) {
        modal.secondHost = secondHost
        modal.progress = "IDLE"
        modal.working = false
        modal.failure = ""
        modal.footer = idleFooter
        modal.inFlight = true
        modal.stopped = false
        modal.open = true
    }

    function preview(secondHost, progress, failure) {
        begin(secondHost)
        modal.stopped = true
        modal.progress = progress
        modal.working = progress === "ECDH"
        modal.failure = failure || ""
        modal.inFlight = false
        modal.footer = modal.working ? "Exchanging keys, about 4 seconds…" : idleFooter
    }

    function run(callback) {
        modal.callback = callback
        Rpc.call("second_host", {}, function(ok, second) {
            begin(ok && second === true)
            poller.start()
            Rpc.call("pair_start", {}, function(ok, value) {
                modal.stopped = true
                poller.stop()
                modal.inFlight = false
                if (ok) {
                    apply("DONE")
                    modal.footer = "Linked."
                    closeLater.ok = true
                    closeLater.start()
                } else {
                    apply("FAILED")
                    modal.footer = "Linking failed, reading the connection parameters…"
                    Rpc.call("pair_failure", { raw: String(value), second_host: modal.secondHost }, function(ok2, text) {
                        modal.failure = ok2 ? text : String(value)
                        modal.footer = ""
                    })
                }
            })
        })
    }

    function apply(p) {
        modal.progress = p
        modal.working = p === "ECDH"
        modal.footer = modal.working ? "Exchanging keys, about 4 seconds…" : idleFooter
    }

    function finish(ok) {
        modal.open = false
        const done = modal.callback
        modal.callback = null
        if (done) done(ok)
    }

    Timer {
        id: poller
        interval: 300
        repeat: true
        onTriggered: Rpc.call("pair_progress", {}, function(ok, p) {
            if (ok && !modal.stopped && p !== modal.progress) modal.apply(p)
        })
    }

    Timer {
        id: closeLater
        property bool ok: false
        interval: 600
        onTriggered: modal.finish(ok)
    }

    Txt {
        Layout.fillWidth: true
        text: modal.failure !== "" ? "Linking failed" : modal.secondHost ? "Two steps to finish linking" : "One step to finish linking"
        strong: true
        font.pixelSize: 17
    }

    Txt {
        Layout.fillWidth: true
        visible: modal.failure !== ""
        text: modal.failure
        dim: true
    }

    Illustration {
        visible: modal.failure === ""
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: 340
        Layout.preferredHeight: 190
        scene: modal.scene
        animated: modal.animatedScene && modal.open
    }

    ColumnLayout {
        visible: modal.failure === ""
        Layout.fillWidth: true
        spacing: 14

        component Step: RowLayout {
            id: stepRow
            property string icon
            property string heading
            property string detail
            property string phase: "pending"
            spacing: 14
            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignTop
                radius: 20
                color: stepRow.phase === "done" ? Qt.alpha(Theme.success, 0.15) : stepRow.phase === "active" ? Qt.alpha(Theme.accent, 0.15) : Qt.alpha(Theme.accent, 0.06)
                Icon {
                    anchors.centerIn: parent
                    name: stepRow.phase === "done" ? "check" : stepRow.icon
                    size: 18
                    color: stepRow.phase === "done" ? Theme.success : stepRow.phase === "active" ? Theme.accent : Qt.alpha(Theme.textPrimary, 0.55)
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Txt { Layout.fillWidth: true; text: stepRow.heading; strong: stepRow.phase === "active"; dim: stepRow.phase === "pending" }
                Txt { Layout.fillWidth: true; text: stepRow.detail; small: true; dim: true }
            }
        }

        Step {
            Layout.fillWidth: true
            visible: modal.secondHost
            icon: "fingerprint"
            heading: "Touch an enrolled finger"
            detail: "Place your finger on the sensor at the top of the device to prove it is you."
            phase: modal.fpState
        }
        Step {
            Layout.fillWidth: true
            icon: "radio"
            heading: "Press the button on the bottom"
            detail: "A single short press. The device blinks white while it waits."
            phase: modal.buttonState
        }
    }

    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

    RowLayout {
        visible: modal.failure === ""
        Layout.fillWidth: true
        spacing: 8
        BusyIndicator { visible: modal.working; running: visible; implicitWidth: 18; implicitHeight: 18 }
        Icon { visible: !modal.working; name: "info"; size: 16; color: Theme.textSecondary }
        Txt { Layout.fillWidth: true; text: modal.footer; small: true; dim: true }
    }

    RowLayout {
        visible: modal.failure !== ""
        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 10
        Item { Layout.fillWidth: true }
        Btn { text: "Close"; kind: "accent"; onClicked: modal.finish(false) }
    }
}
