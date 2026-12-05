import QtQuick
import QtQuick.Shapes

Item {
    id: root
    property string name
    property real size: 20
    property color color: Theme.textPrimary
    readonly property var def: Icons.paths[name]
    implicitWidth: size
    implicitHeight: size

    Shape {
        width: root.def ? root.def.box : 24
        height: width
        scale: root.def ? root.size / root.def.box : 1
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            PathSvg { path: root.def ? root.def.d : "" }
        }
    }
}
