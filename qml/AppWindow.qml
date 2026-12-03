import QtQuick
import QtQuick.Controls

ApplicationWindow {
    id: win
    default property alias contents: content.data
    readonly property alias grabItem: grabRoot
    property bool previewMode: false

    color: Theme.surface
    palette {
        window: Theme.surface
        windowText: Theme.onSurface
        base: Theme.surfaceVariant
        alternateBase: Theme.surface
        text: Theme.onSurface
        button: Theme.surfaceVariant
        buttonText: Theme.onSurface
        highlight: Theme.primary
        highlightedText: Theme.onPrimary
        placeholderText: Theme.dim
        mid: Theme.outline
        midlight: Theme.border
        light: Theme.surface
        dark: Theme.outline
        shadow: Theme.shadow
        toolTipBase: Theme.surfaceVariant
        toolTipText: Theme.onSurface
        link: Theme.primary
    }

    function toast(text, secs) {
        Toasts.show(text, secs)
    }

    function confirm(title, message, yes, callback, danger) {
        confirmModal.ask(title, message, yes, callback, danger)
    }

    function notice(title, message) {
        confirmModal.notice(title, message)
    }

    function gate(title, hint, op, args, callback) {
        gateModal.run(title, hint, op, args, callback)
    }

    function enroll(slot, callback) {
        enrollModal.start(slot, callback)
    }

    function keyAdd(category, callback) {
        keyAddModal.ask(category, callback)
    }

    function linkGuide(callback) {
        linkModal.run(callback)
    }

    function saveGrab(path, done) {
        grabRoot.grabToImage(function(result) {
            const ok = result.saveToFile(path)
            done(ok)
        })
    }

    data: [
        Item {
            id: grabRoot
            anchors.fill: parent

            Rectangle {
                anchors.fill: parent
                color: Theme.surface
            }

            Item {
                id: content
                anchors.fill: parent
            }

            ConfirmModal { id: confirmModal }
            GateModal { id: gateModal }
            EnrollModal { id: enrollModal }
            KeyAddModal { id: keyAddModal }
            LinkGuideModal { id: linkModal }
            ToastHost {}
        }
    ]

    property alias confirmDialog: confirmModal
    property alias gateDialog: gateModal
    property alias enrollDialog: enrollModal
    property alias keyAddDialog: keyAddModal
    property alias linkDialog: linkModal
}
