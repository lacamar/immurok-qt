pragma Singleton
import QtQuick
import com.immurok.settings

QtObject {
    readonly property var colors: JSON.parse(ThemeSource.colors)
    readonly property color primary: colors.mPrimary
    readonly property color onPrimary: colors.mOnPrimary
    readonly property color secondary: colors.mSecondary
    readonly property color onSecondary: colors.mOnSecondary
    readonly property color tertiary: colors.mTertiary
    readonly property color onTertiary: colors.mOnTertiary
    readonly property color error: colors.mError
    readonly property color onError: colors.mOnError
    readonly property color surface: colors.mSurface
    readonly property color onSurface: colors.mOnSurface
    readonly property color surfaceVariant: colors.mSurfaceVariant
    readonly property color onSurfaceVariant: colors.mOnSurfaceVariant
    readonly property color outline: colors.mOutline
    readonly property color shadow: colors.mShadow
    readonly property color hover: colors.mHover
    readonly property color onHover: colors.mOnHover

    readonly property bool dark: surface.hslLightness < 0.5
    readonly property color dim: Qt.alpha(onSurface, 0.62)
    readonly property color card: surfaceVariant
    readonly property color border: Qt.alpha(outline, 0.7)
    readonly property color hoverFill: Qt.alpha(onSurface, 0.07)
    readonly property color accentFill: Qt.alpha(primary, 0.16)
    readonly property color success: dark ? "#57e389" : "#1a7f3c"
    readonly property color warning: dark ? "#f8e45c" : "#9c6a00"
    readonly property color danger: dark ? error : error
    readonly property int radius: 12
    readonly property string mono: "monospace"
}
