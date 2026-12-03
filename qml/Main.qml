import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import com.immurok.settings

ApplicationWindow {
    id: win
    visible: true
    width: 480
    height: 200
    color: "#223344"
    onFrameSwapped: log("frame")
    onSceneGraphError: (e, m) => log("sgerror " + m)
    function log(t) { Backend.local("log", JSON.stringify({text: t})) }
    Item { id: body; anchors.fill: parent
    Column {
        anchors.centerIn: parent
        spacing: 8
        Button { text: "Button" }
        Label { text: Backend.local("version", "{}") + " " + ThemeSource.colors.length }
        Shape {
            width: 24; height: 24
            ShapePath { fillColor: "red"; PathSvg { path: "M19 13h-6v6h-2v-6H5v-2h6V5h2v6h6v2z" } }
        }
    }
    }
    Rectangle { id: tick; width: 1; height: 1; color: "transparent"; x: 0 }
    Timer { interval: 40; repeat: true; running: true; onTriggered: tick.x = (tick.x + 1) % 3 }
    Timer {
        interval: 600; running: true
        onTriggered: {
            win.log("grab start");
            var ok = body.grabToImage(function(r) { win.log("saved " + r.saveToFile("/tmp/claude-1000/-home-lm--local-src/8b766ec0-1905-46a8-ad63-de85179f9138/scratchpad/g/t.png")); Qt.exit(0) });
            win.log("grabToImage returned " + ok + " size " + body.width + "x" + body.height)
        }
    }
}
