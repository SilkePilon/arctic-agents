import QtQuick
import QtQuick.Layouts
import qs.plugin

Rectangle {
    id: root

    property string title
    property var choices: []
    property var value

    signal picked(var value)

    Layout.fillWidth: true
    implicitHeight: 52
    radius: 14
    color: Arctic.tile

    Label {
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        width: pills.x - x - 14
        text: root.title
        color: Arctic.text
        font.pixelSize: 13
        font.weight: Font.Medium
    }

    Row {
        id: pills

        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Repeater {
            model: root.choices

            Rectangle {
                id: pill

                required property var modelData
                readonly property bool on: modelData.value === root.value

                width: words.implicitWidth + 24
                height: 28
                radius: 14
                color: on ? Arctic.accent : area.containsMouse ? Arctic.washStrong : Arctic.wash

                Label {
                    id: words

                    anchors.centerIn: parent
                    text: pill.modelData.title
                    color: pill.on ? Arctic.canvas : Arctic.textDim
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: area

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(pill.modelData.value)
                }
            }
        }
    }
}
