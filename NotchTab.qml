import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.plugin

Scope {
    id: root

    required property var backend
    required property var modelData

    readonly property var sessions: backend.sessions
    readonly property var prefs: backend.prefs
    readonly property bool open: backend.openScreen === modelData.name
    readonly property int bend: 12
    readonly property int band: Arctic.frameThickness
    readonly property int tabWidth: 96
    readonly property int tabHeight: Math.max(40, band + 32)
    readonly property int centre: Math.round(modelData.width / 2 + (prefs.side === "left" ? -1 : 1) * (prefs.distance + tabWidth / 2))

    property real out: open ? 1 : 0
    property int step: 0

    Behavior on out {
        NumberAnimation { duration: Arctic.durationSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Arctic.easeOut }
    }

    Timer {
        running: strip.visible && root.prefs.motion && root.sessions.busy > 0 && !root.sessions.asks
        interval: 1000
        repeat: true
        onTriggered: root.step = (root.step + 1) % 3
    }

    PanelWindow {
        id: strip

        screen: root.modelData
        visible: root.prefs.tab && !root.backend.barred && root.sessions.active > 0
        color: "transparent"
        anchors.top: true
        anchors.left: true
        margins.left: root.centre - implicitWidth / 2
        implicitWidth: root.tabWidth + 2 * root.bend
        implicitHeight: root.tabHeight
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: root.prefs.above ? WlrLayer.Top : WlrLayer.Bottom
        WlrLayershell.namespace: "arctic-agents:tab"

        Silhouette {
            anchors.fill: parent
            band: root.band
            bend: root.bend
        }

        TabFace {
            x: Math.round((parent.width - width) / 2)
            y: root.band + Math.round((root.tabHeight - root.band - height) / 2) - 1
            sessions: root.sessions
            step: root.step
            hovered: tap.containsMouse
            shaded: !root.prefs.above
        }

        MouseArea {
            id: tap

            anchors.fill: parent
            anchors.leftMargin: root.bend
            anchors.rightMargin: root.bend
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.backend.openScreen = root.modelData.name
        }
    }

    LazyLoader {
        active: root.open || root.out > 0

        PanelWindow {
            id: sheet

            readonly property int panelWidth: 360
            readonly property int tabLeft: root.centre - root.tabWidth / 2
            readonly property int panelLeft: Math.max(root.band + root.bend, Math.min(root.modelData.width - panelWidth - root.band - root.bend,
                root.prefs.side === "left" ? tabLeft + root.tabWidth - panelWidth : tabLeft))

            screen: root.modelData
            color: "transparent"
            anchors.top: true
            anchors.left: true
            margins.left: panelLeft - root.bend
            implicitWidth: panelWidth + 2 * root.bend
            implicitHeight: Math.min(root.modelData.height, 720)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "arctic-agents:panel"
            mask: Region { item: body }

            Silhouette {
                x: body.x - bend
                width: body.width + 2 * bend
                height: body.height
                band: root.band
                bend: root.bend
                corner: 12 + 10 * root.out
            }

            Item {
                id: body

                x: root.bend + (sheet.tabLeft - sheet.panelLeft) * (1 - root.out)
                width: root.tabWidth + (sheet.panelWidth - root.tabWidth) * root.out
                height: root.tabHeight + (root.band + panel.height - root.tabHeight) * root.out
                clip: true

                HoverHandler {
                    onHoveredChanged: hovered ? leave.stop() : leave.restart()
                }

                AgentsPanel {
                    id: panel

                    x: root.prefs.side === "left" ? parent.width - width : 0
                    y: root.band
                    width: sheet.panelWidth
                    opacity: Math.max(0, root.out * 2 - 1)
                    backend: root.backend
                    showing: root.open
                    onDone: root.backend.openScreen = ""
                }

                TabFace {
                    x: Math.round((root.prefs.side === "left" ? parent.width - root.tabWidth : 0) + (root.tabWidth - width) / 2)
                    y: root.band + Math.round((root.tabHeight - root.band - height) / 2) - 1
                    opacity: strip.visible ? Math.max(0, 1 - root.out * 3) : 0
                    sessions: root.sessions
                    step: root.step
                }
            }

            Timer {
                id: leave

                interval: 450
                onTriggered: if (root.open)
                    root.backend.openScreen = ""
            }
        }
    }
}
