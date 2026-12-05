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
        windowText: Theme.textPrimary
        base: Theme.surfaceSunken
        alternateBase: Theme.surface
        text: Theme.textPrimary
        button: Theme.surfaceSunken
        buttonText: Theme.textPrimary
        highlight: Theme.accent
        highlightedText: Theme.accentFg
        placeholderText: Theme.textSecondary
        mid: Theme.border
        midlight: Theme.border
        light: Theme.surface
        dark: Theme.border
        toolTipBase: Theme.surfaceSunken
        toolTipText: Theme.textPrimary
        link: Theme.accent
    }

    function closeOverlays() {
        if (gateModal.open) gateModal.cancel()
        if (enrollModal.open) enrollModal.cancel()
        if (confirmModal.open) confirmModal.finish(false)
        if (keyAddModal.open && !keyAddModal.busy) keyAddModal.finish("")
    }

    onVisibleChanged: if (!visible) closeOverlays()

    function toast(text, secs) {
        toastHost.add(text, secs)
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
            ToastHost { id: toastHost }
        }
    ]

    property alias confirmDialog: confirmModal
    property alias gateDialog: gateModal
    property alias enrollDialog: enrollModal
    property alias keyAddDialog: keyAddModal
    property alias linkDialog: linkModal
}
