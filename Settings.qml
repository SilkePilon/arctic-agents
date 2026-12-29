import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.plugin

ColumnLayout {
    id: root

    required property PluginContext plugin
    readonly property alias prefs: store.values
    readonly property bool canBar: Qt.createComponent("InBar.qml").status === Component.Ready
    readonly property bool besideNotch: prefs.tab && (!canBar || prefs.place === "notch")

    spacing: 6

    Prefs {
        id: store
        plugin: root.plugin
    }

    SwitchRow {
        title: "At the top of the screen"
        hint: "While an agent works or needs you. Click it for all sessions."
        checked: root.prefs.tab
        onToggled: on => root.prefs.tab = on
    }

    ChoiceRow {
        visible: root.canBar && root.prefs.tab
        title: "Where"
        choices: [{ value: "bar", title: "In the bar" }, { value: "notch", title: "Beside the notch" }]
        value: root.prefs.place
        onPicked: value => root.prefs.place = value
    }

    ChoiceRow {
        visible: root.besideNotch
        title: "Side"
        choices: [{ value: "left", title: "Left" }, { value: "right", title: "Right" }]
        value: root.prefs.side
        onPicked: value => root.prefs.side = value
    }

    ChoiceRow {
        visible: root.besideNotch
        title: "Distance from the middle"
        choices: [{ value: 130, title: "Near" }, { value: 190, title: "Normal" }, { value: 280, title: "Far" }]
        value: root.prefs.distance
        onPicked: value => root.prefs.distance = value
    }

    SwitchRow {
        visible: root.besideNotch
        title: "Over the bar"
        hint: "Turn on if you use the full-width bar. The tab then also covers the edge of the open notch."
        checked: root.prefs.above
        onToggled: on => root.prefs.above = on
    }

    SwitchRow {
        title: "Tell me"
        hint: "A message when an agent is done or asks you something, unless its window is in front."
        checked: root.prefs.tell
        onToggled: on => root.prefs.tell = on
    }

    SwitchRow {
        title: "Agents on the desktop"
        hint: "Drag the card to move it."
        checked: root.prefs.sessions
        onToggled: on => root.prefs.sessions = on
    }

    ChoiceRow {
        visible: root.prefs.sessions
        title: "Size"
        choices: [{ value: false, title: "List" }, { value: true, title: "Compact" }]
        value: root.prefs.compact
        onPicked: value => root.prefs.compact = value
    }

    SwitchRow {
        title: "Plan usage on the desktop"
        hint: "What is left of your Claude, Codex and Antigravity plans."
        checked: root.prefs.plans
        onToggled: on => root.prefs.plans = on
    }

    ChoiceRow {
        visible: Quickshell.screens.length > 1 && (root.prefs.sessions || root.prefs.plans)
        title: "Cards on"
        choices: Quickshell.screens.slice(0, 4).map(s => ({ value: s.name, title: s.name }))
        value: root.prefs.screen || (Quickshell.screens[0]?.name ?? "")
        onPicked: value => root.prefs.screen = value
    }

    SwitchRow {
        title: "Motion"
        hint: "Off keeps the signs still while agents work."
        checked: root.prefs.motion
        onToggled: on => root.prefs.motion = on
    }
}
