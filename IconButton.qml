import QtQuick

// Bouton rond : blanc plein quand il est actif.
Rectangle {
    id: b
    property alias icon: glyph.text
    property int size: 32
    property bool active: false
    property color tint: Theme.fg
    signal clicked()

    implicitWidth: size
    implicitHeight: size
    radius: size / 2
    color: active ? Theme.fg : area.containsMouse ? Theme.cardHi : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    scale: area.pressed ? 0.92 : 1
    Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutQuad } }

    Icon {
        id: glyph
        anchors.centerIn: parent
        size: Math.round(b.size * 0.55)
        fill: b.active ? 1 : 0
        color: b.active ? Theme.bg : b.tint
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: b.clicked()
    }
}
