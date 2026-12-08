import QtQuick

// Glyphe Material Symbols, trait fin par défaut.
Text {
    property real fill: 0
    property int size: 20
    font.family: Theme.icons
    font.pixelSize: size
    font.variableAxes: ({ "FILL": fill, "wght": 300, "opsz": Math.min(48, Math.max(20, size)), "GRAD": 0 })
    color: Theme.fg
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    Behavior on color { ColorAnimation { duration: Theme.fast } }
}
