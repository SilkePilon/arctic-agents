import QtQuick
import qs.plugin

Rectangle {
    id: root

    required property var sessions
    property bool hovered: false
    property bool shaded: false
    property color accent: Arctic.accent
    property color accentLight: Arctic.accentLight
    property color strong: Arctic.text
    property string family: Arctic.font
    property int step: 0
    property int number: 1
    readonly property int current: sessions.asks ? sessions.waiting : sessions.busy
    readonly property color ink: sessions.asks ? (color.hslLightness > 0.5 ? "#0a0a0a" : "#fafafa") : hovered || shaded ? strong : accentLight

    readonly property int natural: 12 + 6 + figure.implicitWidth + 6 + 13 + 20
    readonly property bool tight: width < natural

    width: natural
    height: 24
    radius: 12
    color: sessions.asks ? (hovered || shaded ? accentLight : accent) : Qt.alpha(accent, (hovered ? 0.3 : 0.18) + (shaded ? 0.2 : 0))

    onCurrentChanged: if (current > 0)
        number = current
    Component.onCompleted: if (current > 0)
        number = current

    Glyph {
        id: glyph

        x: root.tight ? Math.round((root.width - 18 - figure.implicitWidth) / 2) : 10
        anchors.verticalCenter: parent.verticalCenter
        color: root.ink
    }

    Label {
        id: figure

        x: glyph.x + 18
        anchors.verticalCenter: parent.verticalCenter
        text: root.number
        color: root.ink
        font.family: root.family
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }

    Row {
        x: figure.x + figure.implicitWidth + 6
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.tight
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
