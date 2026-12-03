import QtQuick
import QtQuick.Layouts

Card {
    id: hint
    property string text
    Layout.alignment: Qt.AlignHCenter
    Layout.maximumWidth: 460
    pad: 12
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Icon { Layout.alignment: Qt.AlignTop; name: "info"; size: 16; color: Theme.dim }
        Txt { Layout.fillWidth: true; text: hint.text; small: true }
    }
}
