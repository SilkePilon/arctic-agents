import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    required property var plugin
    property bool wanted: false
    property var list: []
    property bool ready: false
    property real now: Date.now()

    function most(plan: var): var {
        return (plan?.limits ?? []).reduce((a, b) => !a || b.used > a.used ? b : a, null);
    }

    function high(limit: var): bool {
        return (limit?.used ?? 0) >= 0.8;
    }

    function percent(limit: var): string {
        return Math.round((limit?.used ?? 0) * 100) + "%";
    }

    function until(limit: var): string {
        const min = Math.ceil(((limit?.resets ?? 0) - now) / 60000);
        return !limit?.resets || min <= 0 ? "" : min < 60 ? "in " + min + "m"
            : min < 48 * 60 ? "in " + Math.round(min / 60) + "h" : "in " + Math.round(min / 1440) + "d";
    }

    function stale(plan: var): string {
        const hours = Math.floor((now - (plan?.at || now)) / 3600000);
        return hours < 1 ? "" : hours < 48 ? hours + "h old" : Math.floor(hours / 24) + "d old";
    }

    function ask(): void {
        if (wanted && !read.running)
            read.running = true;
    }

    onWantedChanged: if (wanted && (!ready || Date.now() - now > 60000))
        ask()
    Component.onCompleted: ask()

    Process {
        id: read

        command: ["python3", root.plugin.dir + "/scripts/usage.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.list = JSON.parse(text).plans;
                } catch (e) {
                    return;
                }
                root.now = Date.now();
                root.ready = true;
            }
        }
        stderr: SplitParser {
            onRead: line => root.plugin.warn(line)
        }
    }

    Timer {
        running: root.wanted
        interval: 300000
        repeat: true
        onTriggered: root.ask()
    }
}
