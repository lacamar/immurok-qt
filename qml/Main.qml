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
        onActionRequested: function(name) { app.handle(name) }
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

    function allHidden() {
        return !main.visible && !setup.visible && !quick.visible && !quick.holding
    }

    function checkExit() {
        if (service || grabPath !== "") return
        if (allHidden()) exitTimer.restart()
    }

    property Timer exitTimer: Timer {
        interval: 400
        onTriggered: if (app.allHidden()) Qt.quit()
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
        else if (scene === "keys-sample") { main.pageIndex = 2; present(main); sample.start(); return { win: main, wait: 3200 } }
        else if (scene === "logs-sample") { main.pageIndex = 5; present(main); sample.start(); return { win: main, wait: 3200 } }
        else if (scene === "firmware-updating") { main.pageIndex = 0; present(main); sample.start(); return { win: main, wait: 3200 } }
        else if (scene === "unlink") { main.pageIndex = 0; sample.start(); return { win: main, wait: 3200 } }
        else if (scene === "quickfill") { quick.open(); return { win: quick, wait: 1500 } }
        return { win: main, wait: 900 }
    }

    property Timer grabber: Timer {
        interval: 500
        running: app.grabPath !== ""
        onTriggered: {
            const target = app.sceneWindow(Util.grabScene())
            settle.target = target.win
            settle.interval = Util.env("IMMUROK_QT_GRAB_DELAY") ? parseInt(Util.env("IMMUROK_QT_GRAB_DELAY")) : target.wait
            settle.start()
        }
    }

    property Timer sample: Timer {
        interval: 2000
        onTriggered: {
            if (Util.grabScene() === "logs-sample") {
                main.logsPage.sample()
            } else if (Util.grabScene() === "keys-sample") {
                main.keysPage.entries = [
                    { index: 0, category: "otp", name: "github", service: "GitHub", line: "" },
                    { index: 1, category: "otp", name: "aws-root", service: "Amazon", line: "" },
                    { index: 0, category: "api", name: "openai", service: "", line: "" },
                    { index: 0, category: "ssh", name: "work-laptop", service: "", line: "ecdsa-sha2-nistp256 AAAA work-laptop" }
                ]
                main.keysPage.shownId = "otp0"
                main.keysPage.shownCode = "492817"
            } else if (Util.grabScene() === "unlink") {
                main.devicePage.run("unpair", 0)
                Rpc.local("log", { text: main.confirmDialog.message })
                Rpc.local("log", { text: "danger " + main.confirmDialog.danger })
            } else {
                main.devicePage.firmware.device = "1.9.0.fb6f"
                main.devicePage.firmware.phase = "updating"
                main.devicePage.firmware.stage = "hop 1/2: writing firmware"
                main.devicePage.firmware.fraction = 0.42
                main.devicePage.firmware.outdated = true
            }
        }
    }

    property Timer settle: Timer {
        property var target
        onTriggered: target.saveGrab(app.grabPath, function(ok) { Qt.exit(ok ? 0 : 3) })
    }

    Component.onCompleted: drain()
}
