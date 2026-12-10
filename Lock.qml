pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.UPower

// Verrouillage : l'heure en points, et on tape. Rien d'autre.
Scope {
    id: root
    property string buffer: ""
    property bool failed: false
    property bool leaving: false

    function submit() {
        if (!buffer || pam.active) return
        failed = false
        pam.start()
    }

    PamContext {
        id: pam
        onResponseRequiredChanged: if (responseRequired) respond(root.buffer)
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.leaving = true
                unlock.start()
            } else {
                root.buffer = ""
                root.failed = true
            }
        }
        onError: { root.buffer = ""; root.failed = true }
    }
    Timer {
        id: unlock
        interval: 260
        onTriggered: { Ui.locked = false; root.leaving = false; root.buffer = ""; root.failed = false }
    }

    WlSessionLock {
        locked: Ui.locked

        WlSessionLockSurface {
            id: surface
            color: Theme.bg

            Item {
                id: view
                anchors.fill: parent
                focus: true
                opacity: 0
                scale: 1.04
                Component.onCompleted: { opacity = Qt.binding(() => root.leaving ? 0 : 1); scale = Qt.binding(() => root.leaving ? 1.03 : 1) }
                Behavior on opacity { NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emph } }
                Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emph } }

                Keys.onPressed: e => {
                    if (pam.active) return
                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.submit()
                    else if (e.key === Qt.Key_Backspace) root.buffer = (e.modifiers & Qt.ControlModifier) ? "" : root.buffer.slice(0, -1)
                    else if (e.key === Qt.Key_Escape) root.buffer = ""
                    else if (e.text && e.text.charCodeAt(0) >= 32) { root.buffer += e.text; root.failed = false }
                    e.accepted = true
                }

                DotGrid { anchors.fill: parent }

                Column {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -60
                    spacing: 44
                    SystemClock { id: clock; precision: SystemClock.Minutes }
                    DotClock {
                        anchors.horizontalCenter: parent.horizontalCenter
                        pitch: 17
                    }
                    Caps {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDate(clock.date, "dddd dd MMMM")
                        font.pixelSize: 13
                        font.letterSpacing: 3
                    }
                }

                // Le mot de passe : un point par caractère.
                Rectangle {
                    id: field
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: parent.height * 0.16
                    width: Math.max(220, dots.implicitWidth + 56)
                    height: 52
                    radius: 26
                    color: Theme.surface
                    border.width: 1
                    border.color: root.failed ? Theme.red : Theme.line
                    Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: Theme.med } }

                    // Recentré en glissant : les points déjà là se décalent doucement, le nouveau apparaît.
                    Row {
                        id: dots
                        x: Math.round((field.width - width) / 2)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Behavior on x { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                        Repeater {
                            model: root.buffer.length
                            Rectangle {
                                width: 8; height: 8; radius: 4
                                color: pam.active ? Theme.dim : Theme.fg
                                opacity: 0
                                Component.onCompleted: opacity = 1
                                Behavior on opacity { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutQuad } }
                            }
                        }
                    }
                    Caps {
                        visible: !root.buffer.length
                        anchors.centerIn: parent
                        text: root.failed ? "Wrong password" : "Type to unlock"
                        color: root.failed ? Theme.red : Theme.faint
                    }

                    SequentialAnimation {
                        id: shake
                        running: false
                        loops: 1
                        NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: -14; duration: 50 }
                        NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: 12; duration: 70 }
                        NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: -6; duration: 60 }
                        NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: 0; duration: 60 }
                    }
                    Connections {
                        target: root
                        function onFailedChanged() { if (root.failed) shake.restart() }
                    }
                }

                Row {
                    anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 36 }
                    spacing: 10
                    readonly property var bat: UPower.displayDevice
                    visible: bat && bat.isLaptopBattery
                    DotBar { width: 64; anchors.verticalCenter: parent.verticalCenter; value: parent.bat ? parent.bat.percentage : 0 }
                    Caps { text: parent.bat ? Math.round(parent.bat.percentage * 100) + "%" : ""; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
    }
}
