import QtQuick
import qs.plugin

Rectangle {
    id: root

    required property var sessions
    property var session: null
    property real time: 0
    readonly property bool asks: session?.state === "waiting"

    signal picked

    height: 44
    radius: 12
    color: asks ? Qt.alpha(Arctic.accent, area.containsMouse ? 0.16 : 0.1) : area.containsMouse ? Arctic.wash : "transparent"

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.sessions.show(root.session);
            root.picked();
        }
    }

    Mark {
        x: 8
        anchors.verticalCenter: parent.verticalCenter
        session: root.session
        time: root.time
    }

    Label {
        x: 42
        y: 6
        width: side.x - x - 10
        text: root.sessions.title(root.session)
        color: root.session?.state === "idle" ? Arctic.textDim : Arctic.text
        font.pixelSize: 12
        font.weight: Font.Medium
    }

    Label {
        x: 42
        y: 23
        width: side.x - x - 10
        text: root.sessions.line(root.session)
        color: root.asks ? Arctic.accentLight : Arctic.textFaint
    }

    Column {
        id: side

        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Label {
            anchors.right: parent.right
            text: root.sessions.age(root.session)
        }

        Label {
            anchors.right: parent.right
            visible: text !== ""
            text: root.sessions.tokens(root.session)
            color: Arctic.textFaint
        }
    }
}
