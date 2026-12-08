import QtQuick

// Une jauge en points : le motif de l'interface.
Item {
    id: bar
    property real value: 0
    property int size: 5
    property int gap: 4
    property color on: Theme.fg
    property color off: Theme.faint
    readonly property int count: Math.max(4, Math.floor((width + gap) / (size + gap)))
    implicitWidth: 140
    implicitHeight: size

    Row {
        spacing: bar.gap
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: bar.count
            Rectangle {
                required property int index
                width: bar.size; height: bar.size; radius: bar.size / 2
                color: index < Math.round(bar.value * bar.count) ? bar.on : bar.off
                Behavior on color { ColorAnimation { duration: 90 } }
            }
        }
    }
}
