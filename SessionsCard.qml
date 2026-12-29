import QtQuick
import qs.plugin

Item {
    id: root

    required property var backend
    readonly property var sessions: backend.sessions
    readonly property int rows: sessions.count > 4 ? 3 : 4
    readonly property int more: Math.max(0, sessions.count - rows)
    readonly property real time: Math.floor(clock.time * 6) / 6

    Ambient {
        id: clock
        active: root.visible && root.backend.prefs.motion && root.sessions.active > 0
    }

    CardHead {
        title: "Agents"
        aside: root.sessions.count > 0 ? root.sessions.summary : ""
        lit: root.sessions.asks
    }

    Column {
        x: 8
        y: 42
        width: parent.width - 16

        Repeater {
            model: Math.min(root.rows, root.sessions.count)

            SessionRow {
                required property int index

                width: parent.width
                sessions: root.sessions
                session: root.sessions.list[index] ?? null
                time: root.time
            }
        }
    }

    Label {
        x: 16
        anchors.verticalCenter: rest.verticalCenter
        visible: root.more > 0
        text: "+" + root.more + " more"
        color: Arctic.textFaint
    }

    Row {
        id: rest

        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        spacing: 6

        Repeater {
            model: Math.min(6, root.more)

            Mark {
                required property int index

                session: root.sessions.list[root.rows + index] ?? null
                time: root.time
            }
        }
    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 12
        visible: root.sessions.count === 0
        spacing: 12

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6

            Repeater {
                model: Object.keys(root.sessions.names)

                Mark {
                    required property string modelData
                    session: ({ agent: modelData, state: "idle" })
                }
            }
        }

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "No agents running"
            font.pixelSize: 13
        }
    }
}
