import QtQuick
import qs.plugin

Item {
    id: root

    required property var backend
    readonly property var plans: backend.plans

    CardHead {
        title: "Plan usage"
    }

    Column {
        x: 16
        y: 46
        width: parent.width - 32
        spacing: 14

        Repeater {
            model: Math.min(3, root.plans.list.length)

            PlanRow {
                required property int index

                width: parent.width
                plans: root.plans
                plan: root.plans.list[index] ?? null
            }
        }
    }

    Label {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 10
        visible: root.plans.list.length === 0
        width: parent.width - 48
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: root.plans.ready ? "Claude Code, Codex and Antigravity show their limits here" : "Asking"
        font.pixelSize: 13
    }
}
