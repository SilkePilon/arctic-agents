import QtQuick
import QtQuick.Effects

Item {
    id: root

    property string name: "agents"
    property color color: "white"

    width: 12
    height: 12
    opacity: color.a

    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("icons/" + root.name + ".svg")
        sourceSize: Qt.size(12 * Screen.devicePixelRatio, 12 * Screen.devicePixelRatio)
        smooth: false
        layer.enabled: true
        layer.effect: MultiEffect {
            brightness: 1
            colorization: 1
            colorizationColor: Qt.rgba(root.color.r, root.color.g, root.color.b, 1)
        }
    }
}
