import QtQuick
import QtQuick.Controls
import com.immurok.settings

ApplicationWindow {
    id: root
    objectName: "root"
    width: 480
    height: 200
    visible: true
    title: "immurok"
    Backend { id: backend; Component.onCompleted: refresh() }
    Label { anchors.centerIn: parent; width: parent.width - 20; wrapMode: Text.Wrap; text: backend.status }
}
