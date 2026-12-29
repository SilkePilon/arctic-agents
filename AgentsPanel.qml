import QtQuick
import qs.plugin

Item {
    id: root

    required property var backend
    property bool showing: false
    property real corner: 0
    readonly property var sessions: backend.sessions
    readonly property var plans: backend.plans
    readonly property real time: Math.floor(clock.time * 10) / 10

    signal done

    height: content.height + 12

    Ambient {
        id: clock
        active: root.showing && root.backend.prefs.motion && root.sessions.active > 0
    }

    ShaderEffect {
        readonly property size resolution: Qt.size(width, height)
        readonly property real cell: 2
        readonly property real time: root.time
        readonly property color ink: Qt.alpha(Arctic.accent, 0.42)
        readonly property real corner: root.corner

        width: parent.width
        height: 108
        fragmentShader: Qt.resolvedUrl("shaders/grain.frag.qsb")
    }

    Column {
        id: content

        width: parent.width

        Item {
            width: parent.width
            height: 108

            Glyph {
                x: 20
                y: 18
                color: root.sessions.active > 0 ? Arctic.accentLight : Arctic.textDim
            }

            Label {
                x: 39
                y: 17
                text: "Agents"
                font.pixelSize: 12
                font.weight: Font.Medium
            }

            Label {
                x: 20
                y: 48
                width: parent.width - 40
                text: root.sessions.summary
                color: root.sessions.active > 0 ? Arctic.text : Arctic.textDim
                font.pixelSize: 24
                font.weight: Font.Bold
                font.letterSpacing: -0.8
            }

            Label {
                x: 20
                y: 81
                width: parent.width - 40
                text: root.sessions.count === 0 ? "Start one in a terminal and it shows up here"
                    : [root.sessions.waiting > 0 && root.sessions.busy > 0 ? root.sessions.busy + " working" : "",
                       root.sessions.idle > 0 ? root.sessions.idle + " done" : ""].filter(t => t !== "").join("  ·  ") || "Click one to go to it"
            }
        }

        ListView {
            x: 12
            width: parent.width - 24
            height: Math.min(6, count) * 46
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            interactive: count > 6
            model: root.sessions.count

            delegate: SessionRow {
                required property int index

                width: ListView.view.width
                sessions: root.sessions
                session: root.sessions.list[index] ?? null
                time: root.time
                onPicked: root.done()
            }
        }

        Column {
            x: 20
            width: parent.width - 40
            topPadding: 12
            visible: root.plans.list.length > 0
            spacing: 12

            Label {
                text: "Plan usage"
                font.weight: Font.Medium
            }

            Repeater {
                model: Math.min(4, root.plans.list.length)

                PlanRow {
                    required property int index

                    width: parent.width
                    plans: root.plans
                    plan: root.plans.list[index] ?? null
                }
            }
        }
    }
}
