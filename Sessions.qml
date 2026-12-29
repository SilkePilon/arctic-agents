import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Scope {
    id: root

    required property var plugin
    property bool wanted: false
    property var list: []
    property bool ready: false
    property real now: Date.now()

    readonly property int count: list.length
    readonly property int waiting: list.filter(s => s.state === "waiting").length
    readonly property int busy: list.filter(s => s.state === "busy").length
    readonly property int idle: count - waiting - busy
    readonly property bool asks: waiting > 0
    readonly property int active: waiting + busy
    readonly property string summary: waiting > 0 ? waiting + (waiting === 1 ? " needs you" : " need you")
        : busy > 0 ? busy + " working" : count > 0 ? "All done" : "None running"

    readonly property var names: ({
        claude: "Claude Code",
        codex: "Codex",
        antigravity: "Antigravity",
        gemini: "Gemini",
        opencode: "OpenCode"
    })

    property var _was: ({})

    signal stopped(session: var)

    function name(session: var): string {
        return names[session?.agent] ?? "Agent";
    }

    function project(session: var): string {
        const path = (session?.cwd ?? "").replace(/\/+$/, "");
        return path === Quickshell.env("HOME") ? "Home" : path.split("/").pop();
    }

    function title(session: var): string {
        return session?.title || project(session) || name(session);
    }

    function line(session: var): string {
        const what = session?.state === "idle" ? "Done" : session?.doing || "Working";
        const where = session?.title ? project(session) : "";
        return where !== "" ? what + "  ·  " + where : what;
    }

    function age(session: var): string {
        const min = Math.floor(Math.max(0, now - (session?.since ?? now)) / 60000);
        return min < 1 ? "now" : min < 60 ? min + "m" : Math.floor(min / 60) + "h";
    }

    function tokens(session: var): string {
        const count = session?.tokens ?? 0;
        return count >= 1e6 ? (count / 1e6).toFixed(1) + "M" : count >= 1000 ? Math.round(count / 1000) + "k" : "";
    }

    function windowOf(session: var): var {
        for (const pid of [session?.pid].concat(session?.parents ?? [])) {
            const found = Hyprland.toplevels.values.find(w => w.lastIpcObject?.pid === pid);
            if (found)
                return found;
        }
        return null;
    }

    function show(session: var): bool {
        const found = windowOf(session);
        found?.wayland?.activate();
        return !!found;
    }

    function take(text: string): void {
        let next;
        try {
            next = JSON.parse(text).sessions;
        } catch (e) {
            return;
        }
        const was = _was;
        const states = {};
        for (const s of next)
            states[s.id] = { state: s.state, since: s.since };
        now = Date.now();
        _was = states;
        list = next;
        if (ready) {
            for (const s of next) {
                const old = was[s.id];
                if (old?.state === "busy" && s.state !== "busy" && (s.state === "waiting" || now - old.since > 30000))
                    stopped(s);
            }
        }
        ready = true;
    }

    onWantedChanged: if (!wanted) {
        retry.stop();
        ready = false;
        _was = {};
        list = [];
    }
    onCountChanged: Hyprland.refreshToplevels()

    Process {
        id: watch

        running: root.wanted
        command: ["python3", root.plugin.dir + "/scripts/agents.py"]
        stdout: SplitParser {
            onRead: line => root.take(line)
        }
        stderr: SplitParser {
            onRead: line => root.plugin.warn(line)
        }
        onExited: if (root.wanted)
            retry.start()
    }

    Timer {
        id: retry

        interval: 60000
        onTriggered: watch.running = Qt.binding(() => root.wanted)
    }

    Timer {
        running: root.wanted && root.count > 0
        interval: 30000
        repeat: true
        onTriggered: root.now = Date.now()
    }
}
