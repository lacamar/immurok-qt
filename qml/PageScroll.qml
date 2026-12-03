import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: scroll
    default property alias content: col.data
    clip: true
    contentWidth: availableWidth
    contentHeight: col.implicitHeight + 48
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    ColumnLayout {
        id: col
        x: 24
        y: 24
        width: scroll.availableWidth - 48
        spacing: 22
    }
}
