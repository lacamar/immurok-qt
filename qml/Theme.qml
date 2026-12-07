pragma Singleton
import QtQuick
import com.immurok.settings

QtObject {
    readonly property var colors: JSON.parse(ThemeSource.colors)
    readonly property string mode: ThemeSource.mode
    readonly property bool systemDark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
    onSystemDarkChanged: ThemeSource.setSystemDark(systemDark)
    Component.onCompleted: ThemeSource.setSystemDark(systemDark)
    readonly property color surface: colors.mSurface
    readonly property bool dark: surface.hslLightness < 0.5
    readonly property color border: Qt.alpha(pick("mOutline", textSecondary), 0.7)
    readonly property color chipBackground: Qt.alpha(textPrimary, 0.07)
    readonly property color focusRing: accent
    readonly property color toastBackground: dark ? "#3a3a40" : "#26262b"
    readonly property color success: dark ? "#57e389" : "#1a7f3c"
    readonly property color warning: dark ? "#f8e45c" : "#9c6a00"
    readonly property color danger: pick("mError", dark ? "#ff7b72" : "#c62828")
    readonly property color dangerFg: pick("mOnError", "#ffffff")
    function pick(key, fallback) { return colors[key] !== undefined ? colors[key] : fallback }
    readonly property color background: pick("mSurface", dark ? "#1c1c1f" : "#ffffff")
    readonly property color sidebar: dark ? Qt.darker(background, 1.25) : Qt.tint(background, Qt.alpha(textPrimary, 0.04))
    readonly property color surfaceSunken: Qt.tint(background, Qt.alpha(textPrimary, 0.03))
    readonly property color textPrimary: pick("mOnSurface", dark ? "#f2f2f4" : "#1b1b20")
    readonly property color textSecondary: pick("mOnSurfaceVariant", dark ? "#a3a3ad" : "#63636d")
    readonly property color accent: pick("mPrimary", dark ? "#3474cc" : "#2f78d6")
    readonly property color accentFg: pick("mOnPrimary", "#ffffff")
    readonly property color accentSoft: Qt.alpha(accent, dark ? 0.26 : 0.12)
    readonly property color accentText: pick("mPrimary", dark ? "#8ab8f0" : "#1f62b8")
    readonly property color hover: Qt.alpha(textPrimary, 0.05)
    readonly property color dangerSoft: Qt.alpha(danger, dark ? 0.16 : 0.09)
    function tone(t) {
        switch (t) {
        case "fresh": return success
        case "due": return warning
        case "owner": return warning
        case "danger": return danger
        default: return textSecondary
        }
    }
    readonly property int radiusSmall: 8
    readonly property int radiusMedium: 12
    readonly property int radiusLarge: 16
    readonly property int contentMaxWidth: 1100
    readonly property color scrim: Qt.rgba(0, 0, 0, dark ? 0.5 : 0.28)
    readonly property string mono: "monospace"
    readonly property int fontTitle: 20
    readonly property int animFast: 120
    readonly property int animMedium: 220
}
