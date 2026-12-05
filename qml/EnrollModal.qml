import QtQuick
import QtQuick.Layouts

Modal {
    id: modal
    property int slot: 0
    readonly property bool isSwitch: slot === 5
    property string stage: "gate"
    property int captured: 0
    property int total: 6
    property string stepHint: ""
    property string arrow: "·"
    property string subtext: ""
    property string errorText: ""
    property bool overlap: false
    property bool finished: true
    property int streamId: -1
    property var callback: null
    property real shakeX: 0
    dismissible: false
    cardWidth: 420

    function start(slot, callback) {
        reset(slot, callback)
        streamId = Rpc.stream("enroll", { slot: slot }, onEvent, function() {
            modal.streamId = -1
            if (!modal.finished) modal.finish("cancelled")
        })
    }

    function reset(slot, callback) {
        modal.slot = slot
        modal.callback = callback
        modal.stage = "gate"
        modal.captured = 0
        modal.total = 6
        modal.errorText = ""
        modal.overlap = false
        modal.finished = false
        modal.open = true
        ring.running = true
    }

    function preview(stage) {
        reset(0, null)
        modal.stage = stage === "gate" ? "gate" : "guide"
        if (stage === "gate") return
        ring.running = false
        modal.captured = 2
        modal.stepHint = "Tilt slightly right 5–10°"
        modal.arrow = "→"
        modal.subtext = "Lift your finger, then press again..."
        if (stage === "failed") {
            modal.errorText = "Enrollment failed. Please try again."
            modal.finished = true
        }
    }

    function finish(outcome) {
        if (modal.finished && outcome !== "failed") return
        modal.finished = true
        modal.open = false
        ring.running = false
        const done = modal.callback
        modal.callback = null
        if (done) done(outcome)
    }

    function cancel() {
        if (streamId >= 0) Rpc.stop(streamId)
        streamId = -1
        finish("cancelled")
    }

    function step(next, captured, total, hint, arrow) {
        modal.stepHint = hint
        modal.arrow = arrow
        modal.captured = captured
        modal.total = Math.max(1, total)
        modal.subtext = captured === 0 ? "Place your finger on the sensor..." : "Lift your finger, then press again..."
    }

    function onEvent(ev) {
        if (modal.finished) return
        switch (ev.t) {
        case "gate":
            modal.stage = "gate"
            ring.running = true
            break
        case "started":
            ring.running = false
            modal.stage = "guide"
            step(1, 0, 6, ev.hint, ev.arrow)
            break
        case "step":
            step(ev.next_step, ev.captured, ev.total, ev.hint, ev.arrow)
            break
        case "lift":
            modal.subtext = "Lift your finger, then press again..."
            break
        case "overlap":
            modal.subtext = "Too similar — shift your finger and press again"
            shake.restart()
            break
        case "processing":
            modal.subtext = "Processing..."
            break
        case "complete":
            finish("enrolled")
            break
        case "cancelled":
            finish("cancelled")
            break
        case "failed":
            ring.running = false
            modal.stage = "guide"
            modal.errorText = ev.message
            modal.finished = true
            break
        }
    }

    function close() {
        modal.finished = false
        finish("failed")
    }

    SequentialAnimation {
        id: shake
        PropertyAction { target: modal; property: "overlap"; value: true }
        NumberAnimation { target: modal; property: "shakeX"; to: -8; duration: 75 }
        NumberAnimation { target: modal; property: "shakeX"; to: 8; duration: 75 }
        NumberAnimation { target: modal; property: "shakeX"; to: -8; duration: 75 }
        NumberAnimation { target: modal; property: "shakeX"; to: 0; duration: 75 }
        PropertyAction { target: modal; property: "overlap"; value: false }
    }

    Txt {
        Layout.fillWidth: true
        text: modal.isSwitch ? "Add switch fingerprint" : "Add Fingerprint"
        strong: true
        font.pixelSize: 18
        horizontalAlignment: Text.AlignHCenter
    }

    ColumnLayout {
        visible: modal.stage === "gate"
        Layout.fillWidth: true
        spacing: 12
        Ring { id: ring; Layout.alignment: Qt.AlignHCenter }
        Txt { Layout.fillWidth: true; text: "Verify with an enrolled finger"; horizontalAlignment: Text.AlignHCenter }
    }

    ColumnLayout {
        visible: modal.stage === "guide"
        Layout.fillWidth: true
        spacing: 12
        Txt {
            Layout.fillWidth: true
            dim: true
            horizontalAlignment: Text.AlignHCenter
            text: modal.isSwitch ? "This finger will only switch between the two hosts." : "Press the sensor six times, shifting slightly each time."
        }
        Card {
            Layout.fillWidth: true
            pad: 18
            spacing: 10
            color: modal.overlap ? Qt.alpha(Theme.warning, 0.25) : Theme.surfaceSunken
            transform: Translate { x: modal.shakeX }
            Txt { Layout.fillWidth: true; text: modal.stepHint; strong: true; font.pixelSize: 18; horizontalAlignment: Text.AlignHCenter }
            Txt {
                Layout.fillWidth: true
                visible: modal.arrow !== "·"
                text: modal.arrow
                font.pixelSize: 30
                horizontalAlignment: Text.AlignHCenter
            }
            Bar {
                Layout.fillWidth: true
                implicitHeight: 18
                fraction: modal.captured / modal.total
                label: "Captured (" + modal.captured + "/" + modal.total + ")"
            }
            Txt { Layout.fillWidth: true; text: modal.subtext; horizontalAlignment: Text.AlignHCenter }
            Txt {
                Layout.fillWidth: true
                visible: modal.errorText !== ""
                text: modal.errorText
                tone: Theme.danger
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 10
        Item { Layout.fillWidth: true }
        Btn { visible: modal.errorText === ""; text: "Cancel"; onClicked: modal.cancel() }
        Btn { visible: modal.errorText !== ""; text: "Close"; kind: "accent"; onClicked: modal.close() }
    }
}
