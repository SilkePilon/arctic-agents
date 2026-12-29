import QtQuick
import QtQuick.Shapes
import qs.plugin

Shape {
    id: root

    property real band: 8
    property real bend: 12
    property real corner: 12

    readonly property real foot: Math.max(band + bend + corner, height)

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeWidth: -1
        fillColor: Arctic.canvas.hslLightness > 0.5 ? "#f6f5f3" : "black"

        startX: 0
        startY: 0
        PathLine { x: root.width; y: 0 }
        PathLine { x: root.width; y: root.band }
        PathArc { x: root.width - root.bend; y: root.band + root.bend; radiusX: root.bend; radiusY: root.bend; direction: PathArc.Counterclockwise }
        PathLine { x: root.width - root.bend; y: root.foot - root.corner }
        PathArc { x: root.width - root.bend - root.corner; y: root.foot; radiusX: root.corner; radiusY: root.corner }
        PathLine { x: root.bend + root.corner; y: root.foot }
        PathArc { x: root.bend; y: root.foot - root.corner; radiusX: root.corner; radiusY: root.corner }
        PathLine { x: root.bend; y: root.band + root.bend }
        PathArc { x: 0; y: root.band; radiusX: root.bend; radiusY: root.bend; direction: PathArc.Counterclockwise }
        PathLine { x: 0; y: 0 }
    }
}
