import QtQuick
import QtQuick.Layouts

Card {
    id: hint
    property string text
    Layout.alignment: Qt.AlignHCenter
    Layout.maximumWidth: 380
    color: Theme.accentSoft
    border.color: Qt.alpha(Theme.accent, 0.4)
    Accessible.role: Accessible.StaticText
    Accessible.name: text
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Icon { Layout.alignment: Qt.AlignTop; name: "info"; size: 16; color: Theme.accent }
        Txt { Layout.fillWidth: true; text: hint.text; small: true }
    }
}
