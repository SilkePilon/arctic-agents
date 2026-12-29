import QtQuick
import QtQuick.Layouts
import qs.plugin

Rectangle {
    id: root

    property string title
    property string hint
    property bool checked: false

    signal toggled(bool on)

    Layout.fillWidth: true
    implicitHeight: Math.max(52, words.implicitHeight + 20)
    radius: 14
    color: area.containsMouse ? Arctic.tileHover : Arctic.tile

    Column {
        id: words

        x: 14
        anchors.verticalCenter: parent.verticalCenter
        width: knob.x - x - 14
        spacing: 2

        Label {
            width: parent.width
            text: root.title
            color: Arctic.text
            font.pixelSize: 13
            font.weight: Font.Medium
        }

        Label {
            width: parent.width
            visible: text !== ""
            text: root.hint
            wrapMode: Text.WordWrap
            color: Arctic.textFaint
        }
    }

    Rectangle {
        id: knob

        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        width: 38
        height: 22
        radius: 11
        color: root.checked ? Arctic.accent : Arctic.washStrong

        Rectangle {
            x: root.checked ? parent.width - width - 3 : 3
            y: 3
            width: 16
            height: 16
            radius: 8
            color: root.checked ? Arctic.canvas : Arctic.textDim

            Behavior on x {
                NumberAnimation { duration: Arctic.durationFast }
            }
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
