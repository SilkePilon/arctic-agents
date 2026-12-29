import QtQuick
import qs.plugin

Rectangle {
    id: root

    required property var sessions
    property bool hovered: false
    property bool shaded: false
    property int step: 0
    property int number: 1
    readonly property int current: sessions.asks ? sessions.waiting : sessions.busy
    readonly property color ink: sessions.asks ? Arctic.canvas : hovered || shaded ? Arctic.text : Arctic.accentLight

    width: 12 + 6 + figure.implicitWidth + 6 + 13 + 20
    height: 24
    radius: 12
    color: sessions.asks ? (hovered || shaded ? Arctic.accentLight : Arctic.accent) : Qt.alpha(Arctic.accent, (hovered ? 0.3 : 0.18) + (shaded ? 0.2 : 0))

    onCurrentChanged: if (current > 0)
        number = current
    Component.onCompleted: if (current > 0)
        number = current

    Glyph {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        color: root.ink
    }

    Label {
        id: figure

        x: 28
        anchors.verticalCenter: parent.verticalCenter
        text: root.number
        color: root.ink
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }

    Row {
        x: figure.x + figure.implicitWidth + 6
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Repeater {
            model: 3

            Rectangle {
                required property int index

                width: 3
                height: 3
                color: root.ink
                opacity: root.sessions.asks || index === root.step ? 1 : 0.35
            }
        }
    }
}
