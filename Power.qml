pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

// Alimentation : ← → pour choisir, Entrée. Les actions sans retour se confirment.
FocusScope {
    id: root
    implicitWidth: row.implicitWidth + 40
    implicitHeight: 150

    readonly property var actions: [
        { icon: "lock", label: "Lock", confirm: false, run: () => Ui.locked = true },
        { icon: "bedtime", label: "Sleep", confirm: false, run: () => Ui.run(["systemctl", "suspend"]) },
        { icon: "logout", label: "Log out", confirm: true, run: () => Ui.hypr("hl.dsp.exit()") },
        { icon: "restart_alt", label: "Restart", confirm: true, run: () => Ui.run(["systemctl", "reboot"]) },
        { icon: "power_settings_new", label: "Shut down", confirm: true, run: () => Ui.run(["systemctl", "poweroff"]) }
    ]
    property int sel: 0
    property int armed: -1
    onSelChanged: armed = -1

    function fire(i) {
        const a = actions[i]
        if (a.confirm && armed !== i) { armed = i; return }
        Ui.close()
        a.run()
    }

    focus: true
    Keys.onLeftPressed: sel = (sel + actions.length - 1) % actions.length
    Keys.onRightPressed: sel = (sel + 1) % actions.length
    Keys.onReturnPressed: fire(sel)
    Keys.onEnterPressed: fire(sel)

    Row {
        id: row
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -6
        spacing: 14
        Repeater {
            model: root.actions
            Column {
                id: action
                required property var modelData
                required property int index
                readonly property bool current: root.sel === index
                readonly property bool armed: root.armed === index
                spacing: 12
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 64; height: 64; radius: 32
                    color: action.armed ? Theme.red : action.current ? Theme.fg : Theme.card
                    Behavior on color { ColorAnimation { duration: Theme.med } }
                    scale: area.pressed ? 0.93 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.fast } }
                    Icon {
                        anchors.centerIn: parent
                        text: action.modelData.icon
                        size: 26
                        fill: action.current ? 1 : 0
                        color: action.current && !action.armed ? Theme.bg : Theme.fg
                    }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: root.sel = action.index
                        onClicked: root.fire(action.index)
                    }
                }
                Caps {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 72
                    horizontalAlignment: Text.AlignHCenter
                    text: action.armed ? "Again" : action.modelData.label
                    color: action.armed ? Theme.red : action.current ? Theme.fg : Theme.dim
                }
            }
        }
    }
}
