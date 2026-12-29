import QtQuick
import Quickshell.Io
import qs.plugin

PluginStore {
    readonly property alias values: values

    JsonAdapter {
        id: values

        property bool tab: true
        property string place: "bar"
        property string side: "right"
        property int distance: 190
        property bool above: false
        property bool tell: true
        property bool sessions: true
        property bool compact: false
        property bool plans: false
        property bool motion: true
        property string screen: ""
        property int sessionsX: 40
        property int sessionsY: 88
        property int plansX: 40
        property int plansY: 336
    }
}
