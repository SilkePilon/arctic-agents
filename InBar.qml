import QtQuick
import qs.plugin

BarItem {
    id: root

    required property var backend

    plugin: backend.plugin
    shown: backend.barred && backend.prefs.tab && backend.sessions.active > 0

    chip: BarChip {
        id: chip

        implicitWidth: face.natural

        TabFace {
            id: face

            width: chip.width
            sessions: root.backend.sessions
            hovered: chip.hovered || chip.open
            accent: chip.accent
            accentLight: chip.accentLight
            strong: chip.ink
            family: chip.font
        }

        Timer {
            running: chip.visible && root.backend.prefs.motion && root.backend.sessions.busy > 0 && !root.backend.sessions.asks
            interval: 1000
            repeat: true
            onTriggered: face.step = (face.step + 1) % 3
        }
    }

    panel: BarPanel {
        id: panel

        implicitHeight: content.height
        onShowingChanged: root.backend.panelOpen = showing
        Component.onDestruction: root.backend.panelOpen = false

        Connections {
            target: root.backend
            function onCloseAsked(): void {
                panel.close();
            }
        }

        AgentsPanel {
            id: content

            width: parent.width
            corner: Arctic.radius
            backend: root.backend
            showing: panel.showing
            onDone: panel.close()
        }
    }
}
