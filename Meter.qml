import QtQuick
import qs.plugin

ShaderEffect {
    property real value: 0
    property bool high: false
    readonly property size resolution: Qt.size(width, height)
    readonly property real cell: 2
    readonly property color ink: high ? "#e5484d" : Arctic.accent
    readonly property color track: Arctic.washStrong

    height: 6
    fragmentShader: Qt.resolvedUrl("shaders/meter.frag.qsb")
}
