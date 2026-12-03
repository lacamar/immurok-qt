pragma Singleton
import QtQuick
import com.immurok.settings

QtObject {
    function utf8Length(text) {
        return unescape(encodeURIComponent(text)).length
    }

    function truncateUtf8(text, maxBytes) {
        let out = text
        while (out.length > 0 && utf8Length(out) > maxBytes) out = out.slice(0, -1)
        return out
    }

    function prettyCode(code) {
        return code.length === 6 ? code.slice(0, 3) + " " + code.slice(3) : code
    }

    function oneLine(text, limit) {
        const flat = text.replace(/[\r\n]/g, " ").trim()
        return flat.length > limit ? flat.slice(0, limit) + "…" : flat
    }

    function escapeHtml(text) {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    function copy(text) {
        Backend.local("clipboard_set", JSON.stringify({ text: text }))
    }

    function env(name) {
        return JSON.parse(Backend.local("env", JSON.stringify({ name: name })))
    }

    function grabPath() {
        return env("IMMUROK_QT_GRAB")
    }

    function grabScene() {
        return env("IMMUROK_QT_GRAB_SCENE") || "device"
    }
}
