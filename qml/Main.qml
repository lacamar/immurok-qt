import QtQuick
import com.immurok.settings

QtObject {
    id: app
    readonly property bool service: Rpc.local("service") === true
    readonly property string grabPath: Util.grabPath()
    property bool firstRunChecked: false

    property MainWindow main: MainWindow {
        onActionRequested: function(name) { app.handle(name) }
        onVisibleChanged: app.checkExit()
        previewMode: app.grabPath !== ""
    }
    property SetupWizard setup: SetupWizard {
        onVisibleChanged: app.checkExit()
        previewMode: app.grabPath !== ""
    }
    property QuickFill quick: QuickFill {
        onVisibleChanged: app.checkExit()
        onHoldEnded: app.checkExit()
        previewMode: app.grabPath !== ""
    }

    function present(window) {
        window.visible = true
        window.raise()
        window.requestActivate()
    }

    function showMain() {
        present(main)
        if (firstRunChecked || grabPath !== "") return
        firstRunChecked = true
        if (Rpc.local("gui_get").setup_completed === false) setup.begin("")
    }

    function closeAll() {
        for (const w of [main, setup, quick]) w.close()
    }

    function checkExit() {
        if (service || grabPath !== "") return
        if (!main.visible && !setup.visible && !quick.visible && !quick.holding) Qt.quit()
    }

    function quit() {
        if (Rpc.local("fw_updating") || service) closeAll()
        else Qt.quit()
    }

    function retire() {
        if (Rpc.local("fw_updating")) return
        Qt.quit()
    }

    function handle(action) {
        if (action === "show") showMain()
        else if (action === "setup") setup.begin("")
        else if (action === "quick-fill") quick.open()
        else if (action === "quit") quit()
        else if (action === "retire") retire()
    }

    function drain() {
        for (const action of JSON.parse(Backend.pending())) handle(action)
    }

    property Connections wire: Connections {
        target: Backend
        function onActivation() { app.drain() }
    }

    function sceneWindow(scene) {
        const pages = { device: 0, features: 1, keys: 2, fingerprints: 3, pam: 4, logs: 5 }
        if (scene in pages) { main.pageIndex = pages[scene]; present(main); return { win: main, wait: 2600 } }
        if (scene.startsWith("setup-")) { setup.begin(scene.slice(6)); return { win: setup, wait: 2200 } }
        present(main)
        if (scene === "confirm") main.confirmDialog.ask("Delete OTP \"example\"?", "This requires a touch on the device and cannot be undone.", "Delete", null, true)
        else if (scene === "gate") main.gateDialog.preview("Test Fingerprint", "Touch the sensor with an enrolled finger")
        else if (scene === "enroll-gate") main.enrollDialog.preview("gate")
        else if (scene === "enroll-guide") main.enrollDialog.preview("guide")
        else if (scene === "enroll-failed") main.enrollDialog.preview("failed")
        else if (scene === "keyadd-otp") main.keyAddDialog.ask("otp", null)
        else if (scene === "keyadd-api") main.keyAddDialog.ask("api", null)
        else if (scene === "keyadd-ssh") main.keyAddDialog.ask("ssh", null)
        else if (scene === "link-first") main.linkDialog.preview(false, "WAIT_BUTTON", "")
        else if (scene === "link-second") main.linkDialog.preview(true, "WAIT_FP", "")
        else if (scene === "link-ecdh") main.linkDialog.preview(true, "ECDH", "")
        else if (scene === "link-failed") main.linkDialog.preview(false, "FAILED", "Linking timed out: the device button was not pressed within 30 seconds. Please try again.")
        else if (scene === "toast") main.toast("Public key copied")
        else if (scene === "quickfill") { quick.open(); return { win: quick, wait: 1500 } }
        return { win: main, wait: 900 }
    }

    property Timer grabber: Timer {
        interval: 500
        running: app.grabPath !== ""
        onTriggered: {
            const target = app.sceneWindow(Util.grabScene())
            settle.target = target.win
            settle.interval = target.wait
            settle.start()
        }
    }

    property Timer settle: Timer {
        property var target
        onTriggered: target.saveGrab(app.grabPath, function(ok) { Qt.exit(ok ? 0 : 3) })
    }

    Component.onCompleted: drain()
}
