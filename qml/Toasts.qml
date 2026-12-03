pragma Singleton
import QtQuick

QtObject {
    signal shown(string text, int secs)

    function show(text, secs) {
        shown(String(text), secs || 3)
    }
}
