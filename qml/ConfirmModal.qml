import QtQuick
import QtQuick.Layouts

Modal {
    id: modal
    property string title
    property string message
    property string yes: "OK"
    property bool danger: false
    property bool single: false
    property var callback: null

    function ask(title, message, yes, callback, danger) {
        modal.title = title
        modal.message = message
        modal.yes = yes || "OK"
        modal.danger = danger === true
        modal.single = false
        modal.callback = callback
        modal.open = true
    }

    function notice(title, message) {
        modal.title = title
        modal.message = message
        modal.yes = "Close"
        modal.danger = false
        modal.single = true
        modal.callback = null
        modal.open = true
    }

    function finish(ok) {
        modal.open = false
        const done = modal.callback
        modal.callback = null
        if (done) done(ok)
    }

    onDismissed: finish(false)

    Txt { Layout.fillWidth: true; text: modal.title; strong: true; font.pixelSize: 18 }
    Txt { Layout.fillWidth: true; text: modal.message; dim: true }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 10
        Item { Layout.fillWidth: true }
        Btn { visible: !modal.single; text: "Cancel"; onClicked: modal.finish(false) }
        Btn { text: modal.yes; kind: modal.danger ? "danger" : "accent"; onClicked: modal.finish(true) }
    }
}
