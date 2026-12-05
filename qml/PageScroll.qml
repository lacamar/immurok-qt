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
        y: 24
        width: Math.min(scroll.availableWidth - 48, Theme.contentMaxWidth)
        x: (scroll.availableWidth - width) / 2
        spacing: 20
    }
}
