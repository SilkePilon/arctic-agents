import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.plugin

Scope {
    id: root

    required property PluginContext plugin

    readonly property alias prefs: store.values
    readonly property alias sessions: sessions
    readonly property alias plans: plans
    readonly property var deskScreen: Quickshell.screens.find(s => s.name === prefs.screen) ?? Quickshell.screens[0] ?? null
    property string openScreen: ""
    property bool panelOpen: false
    property var barItem: null
    readonly property bool barred: barItem !== null && prefs.place === "bar"
    readonly property bool panelShown: openScreen !== "" || panelOpen

    signal closeAsked

    function open(): void {
        if (panelShown)
            return;
        if (barred)
            barItem.toggle();
        else
            openScreen = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0].name;
    }

    function close(): void {
        openScreen = "";
        closeAsked();
    }

    Component.onCompleted: {
        const item = Qt.createComponent("InBar.qml");
        if (item.status === Component.Ready)
            barItem = item.createObject(root, { backend: root });
    }

    Prefs {
        id: store
        plugin: root.plugin
    }

    Sessions {
        id: sessions

        plugin: root.plugin
        wanted: root.prefs.tab || root.prefs.tell || root.prefs.sessions || root.panelShown
        onStopped: session => {
            plans.ask();
            if (root.prefs.tell && !windowOf(session)?.activated)
                Arctic.toast(title(session), name(session) + (session.state === "waiting" ? " needs you" : " is done"));
        }
    }

    Plans {
        id: plans

        plugin: root.plugin
        wanted: root.prefs.plans || root.panelShown
    }

    Variants {
        model: Quickshell.screens

        NotchTab {
            backend: root
        }
    }

    DeskWindow {
        backend: root
        place: "sessions"
        shown: root.prefs.sessions
        cardWidth: root.prefs.compact ? 176 : 360
        cardHeight: root.prefs.compact ? 176 : 232
        face: root.prefs.compact ? compactFace : listFace
    }

    DeskWindow {
        backend: root
        place: "plans"
        shown: root.prefs.plans
        cardHeight: 46 + Math.max(1, Math.min(3, plans.list.length)) * 60
        face: plansFace
    }

    Component {
        id: listFace
        SessionsCard { backend: root }
    }

    Component {
        id: compactFace
        CompactCard { backend: root }
    }

    Component {
        id: plansFace
        PlansCard { backend: root }
    }

    IpcHandler {
        target: "agents"

        function toggle(): void {
            root.panelShown ? root.close() : root.open();
        }
        function open(): void {
            root.open();
        }
        function close(): void {
            root.close();
        }
    }
}
