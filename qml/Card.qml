import QtQuick
import QtQuick.Layouts

Rectangle {
    id: card
    property int pad: 14
    property int spacing: 6
    default property alias content: col.data
    radius: Theme.radius
    color: Theme.card
    border.color: Theme.border
    border.width: 1
    implicitHeight: col.implicitHeight + pad * 2
    implicitWidth: col.implicitWidth + pad * 2

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: card.pad
        spacing: card.spacing
    }
}
