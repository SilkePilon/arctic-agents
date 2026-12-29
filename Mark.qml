import QtQuick
import qs.plugin

Item {
    id: root

    property var session: null
    property real time: 0
    readonly property bool asks: session?.state === "waiting"
    readonly property bool works: session?.state === "busy"

    width: 24
    height: 24

    ShaderEffect {
        readonly property size resolution: Qt.size(width, height)
        readonly property real cell: Math.max(1, Math.round(1.6 * Screen.devicePixelRatio)) / Screen.devicePixelRatio
        readonly property real time: root.time + ((root.session?.started ?? 0) / 1000) % 7
        readonly property real radius: 8
        readonly property real busy: root.works ? 1 : 0
        readonly property real asks: root.asks ? 1 : 0
        readonly property color plate: root.asks ? Arctic.accent : root.works ? Qt.alpha(Arctic.accent, 0.14) : Arctic.wash
        readonly property color ink: root.asks ? Arctic.accentLight : root.works ? Arctic.accent : Arctic.textFaint
        readonly property color light: root.asks ? "white" : Arctic.accentLight

        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("shaders/mark.frag.qsb")
    }

    Glyph {
        anchors.centerIn: parent
        name: root.session?.agent ?? "agents"
        color: root.asks ? Arctic.canvas : root.works ? Arctic.accentLight : Arctic.textDim
    }
}
