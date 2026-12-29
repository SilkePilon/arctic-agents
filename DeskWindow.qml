import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.plugin

Scope {
    id: root

    required property var backend
    required property string place
    property bool shown: false
    property int cardWidth: 360
    property int cardHeight: 232
    property Component face

    readonly property var target: backend.deskScreen
    readonly property int room: Arctic.frameThickness + 8
    readonly property int keptX: fit(backend.prefs[place + "X"], cardWidth, target?.width ?? 0)
    readonly property int keptY: fit(backend.prefs[place + "Y"], cardHeight, target?.height ?? 0)
    property int movedX: keptX
    property int movedY: keptY

    function fit(at: real, size: int, space: int): int {
        return Math.round(Math.max(room, Math.min(space - size - room, at)));
    }

    LazyLoader {
        active: root.shown && root.target !== null

        PanelWindow {
            screen: root.target
            color: "transparent"
            anchors.top: true
            anchors.left: true
            margins.left: root.keptX
            margins.top: root.keptY
            implicitWidth: root.cardWidth
            implicitHeight: root.cardHeight
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "arctic-agents:card"

            Rectangle {
                anchors.fill: parent
                radius: Arctic.radius
                color: Arctic.tile
                opacity: drag.active ? 0.4 : 1

                Loader {
                    anchors.fill: parent
                    sourceComponent: root.face
                }

                DragHandler {
                    id: drag

                    target: null
                    cursorShape: active ? Qt.ClosedHandCursor : undefined
                    onTranslationChanged: if (active) {
                        root.movedX = root.fit(root.keptX + translation.x, root.cardWidth, root.target.width);
                        root.movedY = root.fit(root.keptY + translation.y, root.cardHeight, root.target.height);
                    }
                    onActiveChanged: {
                        if (active)
                            return;
                        root.backend.prefs[root.place + "X"] = root.movedX;
                        root.backend.prefs[root.place + "Y"] = root.movedY;
                    }
                }
            }

            PanelWindow {
                screen: root.target
                visible: drag.active
                color: "transparent"
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                mask: Region {}
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "arctic-agents:move"

                Rectangle {
                    x: root.movedX
                    y: root.movedY
                    width: root.cardWidth
                    height: root.cardHeight
                    radius: Arctic.radius
                    color: Qt.alpha(Arctic.accent, 0.35)
                }
            }
        }
    }
}
