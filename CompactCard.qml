import QtQuick
import qs.plugin

Item {
    id: root

    required property var backend
    readonly property var sessions: backend.sessions
    readonly property bool asks: sessions.asks
    readonly property int most: 5
    readonly property real time: Math.floor(clock.time * 6) / 6

    Ambient {
        id: clock
        active: root.visible && root.backend.prefs.motion && root.sessions.active > 0
    }

    CardHead {
        title: "Agents"
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.sessions.count > 0
        cursorShape: Qt.PointingHandCursor
        onClicked: root.sessions.show(root.sessions.list[0])
    }

    Label {
        x: 16
        y: 36
        text: root.asks ? root.sessions.waiting : root.sessions.busy
        color: root.asks ? Arctic.accentLight : Arctic.text
        font.pixelSize: 42
        font.weight: Font.DemiBold
        font.letterSpacing: -1.5
    }

    Label {
        x: 16
        y: 92
        text: root.asks ? (root.sessions.waiting === 1 ? "needs you" : "need you")
            : root.sessions.idle > 0 ? "at work, " + root.sessions.idle + " done" : "at work"
        color: root.asks ? Arctic.accentLight : Arctic.textDim
    }

    Row {
        x: 16
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        spacing: 6

        Repeater {
            model: root.sessions.count > root.most ? root.most - 1 : root.sessions.count

            Mark {
                required property int index

                session: root.sessions.list[index] ?? null
                time: root.time
            }
        }

        Rectangle {
            visible: root.sessions.count > root.most
            width: 24
            height: 24
            radius: 8
            color: Arctic.wash

            Label {
                anchors.centerIn: parent
                text: "+" + (root.sessions.count - root.most + 1)
                font.pixelSize: 10
            }
        }
    }
}
