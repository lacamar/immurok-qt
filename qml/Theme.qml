pragma Singleton
import QtQuick
import com.immurok.settings

QtObject {
    readonly property var colors: JSON.parse(ThemeSource.colors)
    readonly property string mode: ThemeSource.mode
    readonly property bool systemDark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
    onSystemDarkChanged: ThemeSource.setSystemDark(systemDark)
    Component.onCompleted: ThemeSource.setSystemDark(systemDark)
    readonly property color primary: colors.mPrimary
    readonly property color primaryFg: colors.mOnPrimary
    readonly property color secondary: colors.mSecondary
    readonly property color secondaryFg: colors.mOnSecondary
    readonly property color tertiary: colors.mTertiary
    readonly property color tertiaryFg: colors.mOnTertiary
    readonly property color error: colors.mError
    readonly property color errorFg: colors.mOnError
    readonly property color surface: colors.mSurface
    readonly property color fg: colors.mOnSurface
    readonly property color surfaceVariant: colors.mSurfaceVariant
    readonly property color fgVariant: colors.mOnSurfaceVariant
    readonly property color outline: colors.mOutline
    readonly property color shadow: colors.mShadow
    readonly property color hoverFg: colors.mOnHover

    readonly property bool dark: surface.hslLightness < 0.5
    readonly property color dim: Qt.alpha(fg, 0.62)
    readonly property color card: surfaceVariant
    readonly property color border: Qt.alpha(outline, 0.7)
    readonly property color hoverFill: Qt.alpha(fg, 0.07)
    readonly property color accentFill: Qt.alpha(primary, 0.16)
    readonly property color chipBackground: Qt.alpha(fg, 0.07)
    readonly property color focusRing: primary
    readonly property color toastBackground: dark ? "#3a3a40" : "#26262b"
    readonly property color success: dark ? "#57e389" : "#1a7f3c"
    readonly property color warning: dark ? "#f8e45c" : "#9c6a00"
    readonly property color danger: dark ? error : error
    function pick(key, fallback) { return colors[key] !== undefined ? colors[key] : fallback }
    readonly property color background: pick("mSurface", dark ? "#1c1c1f" : "#ffffff")
    readonly property color sidebar: pick("mSurface", dark ? "#151517" : "#f4f4f6")
    readonly property color surfaceSunken: Qt.tint(background, Qt.alpha(textPrimary, 0.03))
    readonly property color textPrimary: pick("mOnSurface", dark ? "#f2f2f4" : "#1b1b20")
    readonly property color textSecondary: pick("mOnSurfaceVariant", dark ? "#a3a3ad" : "#63636d")
    readonly property color accent: pick("mPrimary", dark ? "#3474cc" : "#2f78d6")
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
    readonly property int radius: 12
    readonly property int radiusSmall: 8
    readonly property int radiusMedium: 12
    readonly property int radiusLarge: 16
    readonly property int contentMaxWidth: 1100
    readonly property color scrim: Qt.rgba(0, 0, 0, dark ? 0.5 : 0.28)
    readonly property string mono: "monospace"
    readonly property int animMedium: 220
}
