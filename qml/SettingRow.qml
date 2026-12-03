import QtQuick
import QtQuick.Layouts

Item {
    id: row
    property string title
    property string subtitle
    property bool subtitleMono: false
    property int subtitleSize: 12
    property bool subtitleBold: false
    property color subtitleTone: Theme.dim
    property color titleTone: Theme.onSurface
    property alias prefix: pre.data
    property alias subtitleItem: sub
    default property alias suffix: suf.data
    Layout.fillWidth: true
    implicitHeight: Math.max(56, inner.implicitHeight + 20)

    RowLayout {
        id: inner
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 12

        RowLayout {
            id: pre
            spacing: 8
            visible: children.length > 0
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Txt {
                Layout.fillWidth: true
                text: row.title
                tone: row.titleTone
            }
            Txt {
                id: sub
                Layout.fillWidth: true
                visible: text !== ""
                text: row.subtitle
                tone: row.subtitleTone
                font.pixelSize: row.subtitleSize
                font.bold: row.subtitleBold
                font.family: row.subtitleMono ? Theme.mono : font.family
            }
        }

        RowLayout {
            id: suf
            spacing: 8
            visible: children.length > 0
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Theme.border
        opacity: 0.6
    }
}
