import QtQuick
import QtQuick.Layouts

Modal {
    id: modal
    property string title
    property string hint
    property bool cancelled: false
    property bool settled: false
    property var callback: null
    property var outcome: null
    dismissible: false
    cardWidth: 360

    function run(title, hint, op, args, callback) {
        begin(title, hint, callback)
        Rpc.call(op, args, function(ok, value) {
            if (modal.cancelled) return
            ring.running = false
            modal.settled = true
            modal.hint = ok ? "Verified, processing…" : Rpc.friendly(value)
            modal.outcome = { ok: ok, value: value }
            hold.interval = ok ? 300 : 1500
            hold.start()
        })
    }

    function begin(title, hint, callback) {
        modal.title = title
        modal.hint = hint
        modal.callback = callback
        modal.cancelled = false
        modal.settled = false
        modal.open = true
        ring.running = true
    }

    function preview(title, hint) {
        begin(title, hint, null)
    }

    function cancel() {
        if (modal.cancelled) return
        modal.cancelled = true
        ring.running = false
        if (!modal.settled) Rpc.call("cancel_gate", {})
        modal.open = false
    }

    Timer {
        id: hold
        onTriggered: {
            modal.open = false
            const done = modal.callback
            modal.callback = null
            if (done) done(modal.outcome.ok, modal.outcome.value)
        }
    }

    Txt { Layout.fillWidth: true; text: modal.title; strong: true; font.pixelSize: 18; horizontalAlignment: Text.AlignHCenter }
    Ring { id: ring; Layout.alignment: Qt.AlignHCenter }
    Txt { Layout.fillWidth: true; text: modal.hint; dim: true; horizontalAlignment: Text.AlignHCenter }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 6
        Item { Layout.fillWidth: true }
        Btn { text: "Cancel"; enabled: !modal.settled; onClicked: modal.cancel() }
    }
}
