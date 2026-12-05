import QtQuick
import QtQuick.Layouts

Item {
    id: row
    property string title
    property string subtitle
    property bool subtitleMono: false
    property int subtitleSize: 12
    property bool subtitleBold: false
    property color subtitleTone: Theme.textSecondary
    property color titleTone: Theme.textPrimary
    property bool clickable: false
    signal activated
    property alias prefix: pre.data
    property alias subtitleItem: sub
    default property alias suffix: suf.data
    Layout.fillWidth: true
    implicitHeight: Math.max(52, inner.implicitHeight + 24)

    TapHandler {
        enabled: row.clickable
        onTapped: row.activated()
    }

    RowLayout {
        id: inner
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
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
