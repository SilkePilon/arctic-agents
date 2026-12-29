import QtQuick
import qs.plugin

Item {
    id: root

    property string title
    property string aside
    property bool lit: false

    width: parent.width
    height: 42

    Glyph {
        x: 16
        y: 16
        color: Arctic.accentLight
    }

    Label {
        x: 35
        y: 15
        text: root.title
        font.pixelSize: 12
        font.weight: Font.Medium
    }

    Label {
        anchors.right: parent.right
        anchors.rightMargin: 16
        y: 16
        text: root.aside
        color: root.lit ? Arctic.accentLight : Arctic.textFaint
    }
}
