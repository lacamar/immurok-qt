import QtQuick
import QtQuick.Controls
import com.immurok.settings

ApplicationWindow {
    visible: true
    width: 340
    height: 200
    Label { anchors.centerIn: parent; text: Backend.local("auth_args", "{}") }
}
