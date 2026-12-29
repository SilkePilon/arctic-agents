import QtQuick
import qs.plugin

Item {
    id: root

    required property var plans
    property var plan: null
    readonly property var limits: (plan?.limits ?? []).slice(0, 2)

    height: 46

    Mark {
        session: ({ agent: root.plan?.agent, state: "idle" })
    }

    Label {
        x: 34
        width: old.x - x - 8
        text: root.plan?.name ?? ""
        color: Arctic.text
        font.pixelSize: 12
        font.weight: Font.Medium
    }

    Label {
        id: old

        anchors.right: parent.right
        text: root.plans.stale(root.plan)
        color: Arctic.textFaint
    }

    Row {
        x: 34
        y: 21
        spacing: 14

        Repeater {
            model: root.limits.length

            Item {
                id: cell

                required property int index
                readonly property var limit: root.limits[index] ?? null
                readonly property bool high: root.plans.high(limit)

                width: (root.width - 34 - 14 * (root.limits.length - 1)) / Math.max(1, root.limits.length)
                height: 25

                Meter {
                    width: parent.width
                    value: cell.limit?.used ?? 0
                    high: cell.high
                }

                Label {
                    y: 11
                    width: amount.x - 6
                    text: [cell.limit?.name ?? "", root.plans.until(cell.limit)].filter(t => t !== "").join("  ·  ")
                    color: Arctic.textFaint
                }

                Label {
                    id: amount

                    y: 11
                    anchors.right: parent.right
                    text: root.plans.percent(cell.limit)
                    color: cell.high ? "#ff9592" : Arctic.textDim
                }
            }
        }
    }
}
