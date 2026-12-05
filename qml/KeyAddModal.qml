import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

Modal {
    id: modal
    property string category: "otp"
    property bool busy: false
    property string errorText: ""
    property string primaryLabel: category === "ssh" ? "Generate on device" : "Add"
    property string progressLabel: ""
    property var callback: null
    property string pickMode: ""
    dismissible: false
    cardWidth: 460

    readonly property var limits: ({ ssh: 15, otp: 29, api: 31 })

    function ask(category, callback) {
        modal.category = category
        modal.callback = callback
        modal.busy = false
        modal.errorText = ""
        modal.progressLabel = ""
        nameField.text = ""
        serviceField.text = ""
        secretField.text = ""
        modal.open = true
    }

    function finish(name) {
        modal.busy = false
        modal.open = false
        const done = modal.callback
        modal.callback = null
        if (done && name) done(name)
    }

    function setBusy(on) {
        modal.busy = on
        if (on) modal.errorText = ""
    }

    function submit() {
        const name = nameField.text.trim()
        if (name === "") { modal.errorText = "Name cannot be empty."; return }
        setBusy(true)
        if (modal.category === "ssh") {
            Rpc.call("key_generate_ssh", { name: name }, function(ok, value) {
                if (ok) finish(name)
                else { setBusy(false); modal.errorText = "Generate failed: " + value }
            })
        } else if (modal.category === "otp") {
            Rpc.call("key_add_otp", { name: name, service: serviceField.text.trim(), secret: secretField.text }, function(ok, value) {
                if (ok) finish(name)
                else {
                    setBusy(false)
                    modal.errorText = String(value).startsWith("Invalid base32") ? value : "Add failed: " + value
                }
            })
        } else {
            Rpc.call("key_add_api", { name: name, value: secretField.text }, function(ok, value) {
                if (ok) finish(name)
                else { setBusy(false); modal.errorText = "Add failed: " + value }
            })
        }
    }

    function pathOf(url) {
        return decodeURIComponent(url.toString().replace("file://", ""))
    }

    function importFile(path) {
        if (modal.category === "ssh") {
            const name = nameField.text.trim()
            setBusy(true)
            Rpc.call("key_import_ssh", { name: name, path: path }, function(ok, value) {
                if (ok) finish(name)
                else { setBusy(false); modal.errorText = "Import failed: " + value }
            })
            return
        }
        Rpc.call("otp_import_read", { path: path }, function(ok, info) {
            if (!ok) { modal.errorText = String(info); return }
            const note = info.skipped > 0 ? " (" + info.skipped + " skipped: only TOTP / SHA1 / 6-digit / 30 s supported)" : ""
            ApplicationWindow.window.confirm(
                "Import " + info.count + " OTP entr" + (info.count === 1 ? "y" : "ies") + "?",
                "Touch the device when asked." + note, "Import",
                function(yes) { if (yes) runImport(path, info.count) })
        })
    }

    function runImport(path, count) {
        setBusy(true)
        Rpc.stream("otp_import", { path: path },
            function(ev) { modal.progressLabel = "Importing " + ev.index + "/" + ev.total + ": " + ev.name },
            function(ok, result) {
                modal.progressLabel = ""
                if (!ok) { setBusy(false); modal.errorText = String(result); return }
                if (result.error === null && result.imported === result.total) {
                    finish(result.imported + " entries")
                    return
                }
                setBusy(false)
                modal.errorText = result.error === null
                    ? "Imported " + result.imported + "/" + result.total + " entries."
                    : "Imported " + result.imported + "/" + result.total + " entries; stopped at: " + result.error
            })
    }

    function askFile() {
        if (modal.category === "ssh" && nameField.text.trim() === "") { modal.errorText = "Name cannot be empty."; return }
        fileDialog.title = modal.category === "ssh" ? "Choose a private key file" : "Choose an OTP export (andOTP .json or otpauth .csv)"
        fileDialog.open()
    }

    FileDialog {
        id: fileDialog
        onAccepted: modal.importFile(modal.pathOf(selectedFile))
    }

    component Field: RowLayout {
        id: field
        property string label
        property alias text: input.text
        property int maxBytes: 0
        property bool secret: false
        property bool reveal: false
        Layout.fillWidth: true
        spacing: 12
        Txt { Layout.preferredWidth: 70; text: field.label }
        TextField {
            id: input
            Layout.fillWidth: true
            enabled: !modal.busy
            echoMode: field.secret && !field.reveal ? TextInput.Password : TextInput.Normal
            onTextChanged: if (field.maxBytes > 0 && Util.utf8Length(text) > field.maxBytes) text = Util.truncateUtf8(text, field.maxBytes)
            onAccepted: modal.submit()
        }
        Btn {
            visible: field.secret
            kind: "flat"
            iconName: "eye"
            implicitWidth: 34
            onClicked: field.reveal = !field.reveal
        }
    }

    Txt {
        Layout.fillWidth: true
        text: modal.category === "ssh" ? "Add SSH key" : modal.category === "otp" ? "Add OTP entry" : "Add API key"
        strong: true
        font.pixelSize: 18
    }
    Txt {
        Layout.fillWidth: true
        dim: true
        small: true
        visible: modal.category !== "api"
        text: modal.category === "ssh" ? "ECDSA P-256. The private key never leaves the device."
            : "TOTP, SHA-1, 6 digits, 30 s. Paste an otpauth:// URI into Secret to fill everything."
    }

    Field { id: nameField; label: "Name"; maxBytes: modal.limits[modal.category] }
    Field { id: serviceField; visible: modal.category === "otp"; label: "Service"; maxBytes: 29 }
    Field {
        id: secretField
        visible: modal.category !== "ssh"
        label: modal.category === "otp" ? "Secret" : "Value"
        secret: true
        onTextChanged: {
            if (modal.category !== "otp" || !text.trim().startsWith("otpauth://")) return
            const parsed = Rpc.local("otpauth_parse", { text: text })
            if (parsed.error) { modal.errorText = parsed.error; return }
            nameField.text = parsed.name
            serviceField.text = parsed.service
            text = parsed.secret
            modal.errorText = ""
        }
    }

    Txt {
        Layout.fillWidth: true
        visible: modal.errorText !== ""
        text: modal.errorText
        tone: Theme.danger
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 10
        Item { Layout.fillWidth: true }
        Btn { text: "Cancel"; enabled: !modal.busy; onClicked: modal.finish("") }
        Btn { visible: modal.category !== "api"; text: "Import from file…"; enabled: !modal.busy; onClicked: modal.askFile() }
        Btn {
            kind: "accent"
            enabled: !modal.busy
            text: modal.busy ? (modal.progressLabel !== "" ? modal.progressLabel : "Touch the device…") : modal.primaryLabel
            onClicked: modal.submit()
        }
    }
}
