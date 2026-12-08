pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

// Vue d'ensemble : les workspaces de l'écran, fenêtres en direct.
// Clic : y aller. Glisser une fenêtre sur un autre workspace : l'y déplacer.
Scope {
    id: root
    property bool open: false
    property bool shown: false
    property string screenName: ""

    function show() {
        if (open) return
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()
        screenName = Ui.focusedScreen
        Ui.close()
        open = true
    }
    function hide() { shown = false; closer.restart() }
    function toggle() { if (open && shown) hide(); else show() }
    Timer { id: closer; interval: Theme.med; onTriggered: root.open = false }

    LazyLoader {
        active: root.open

        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === root.screenName) ?? Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "dot-overview"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            readonly property HyprlandMonitor monitor: Hyprland.monitors.values.find(m => m.name === root.screenName) ?? null
            readonly property var workspaces: Hyprland.workspaces.values
                .filter(w => w.id > 0 && w.monitor === monitor)
                .sort((a, b) => a.id - b.id)
            readonly property int count: workspaces.length + 1
            readonly property int cols: count <= 2 ? 2 : count <= 4 ? 2 : count <= 9 ? 3 : 4
            readonly property real cardW: Math.min(620, (width * 0.86 - (cols - 1) * 28) / cols)
            readonly property real cardH: cardW * height / width
            readonly property real k: cardW / width

            Component.onCompleted: root.shown = true

            Rectangle {
                anchors.fill: parent
                color: Theme.bg
                opacity: root.shown ? 0.94 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                MouseArea { anchors.fill: parent; onClicked: root.hide() }
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.hide()
                Keys.onPressed: e => {
                    const i = e.key - Qt.Key_1
                    if (i >= 0 && i < win.workspaces.length) win.go(win.workspaces[i].id)
                }
            }

            function go(id) {
                Ui.hypr(`hl.dsp.focus({ workspace = ${id} })`)
                root.hide()
            }

            Grid {
                id: grid
                anchors.centerIn: parent
                columns: win.cols
                spacing: 28
                opacity: root.shown ? 1 : 0
                scale: root.shown ? 1 : 0.94
                Behavior on opacity { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emph } }

                Repeater {
                    model: [...win.workspaces, null]
                    Card {}
                }
            }

            // Un workspace en miniature. null = « nouveau ».
            component Card: Column {
                id: card
                required property var modelData
                required property int index
                readonly property bool isNew: modelData === null
                readonly property bool current: !isNew && win.monitor && win.monitor.activeWorkspace === modelData
                property bool dropHover: false
                property bool dragging: false
                z: dragging ? 10 : 0
                spacing: 10

                function target() { return isNew ? `"emptynm"` : modelData.id }

                Rectangle {
                    id: frame
                    width: win.cardW
                    height: win.cardH
                    radius: 18
                    color: card.isNew ? "transparent" : Theme.surface
                    border.width: card.current || card.dropHover ? 2 : 1
                    border.color: card.dropHover ? Theme.red : card.current ? Theme.fg : Theme.line

                    MouseArea {
                        anchors.fill: parent
                        onClicked: win.go(card.target())
                    }
                    Icon {
                        visible: card.isNew
                        anchors.centerIn: parent
                        text: "add"; size: 34; color: Theme.faint
                    }

                    Repeater {
                        model: card.isNew ? [] : card.modelData.toplevels.values.filter(t => t.lastIpcObject && t.lastIpcObject.at)
                        Item {
                            id: thumb
                            required property HyprlandToplevel modelData
                            readonly property var ipc: modelData.lastIpcObject
                            readonly property real bx: (ipc.at[0] - (win.monitor ? win.monitor.x : 0)) * win.k
                            readonly property real by: (ipc.at[1] - (win.monitor ? win.monitor.y : 0)) * win.k
                            x: bx; y: by
                            width: ipc.size[0] * win.k
                            height: ipc.size[1] * win.k
                            readonly property bool dragging: ma.drag.active
                            onDraggingChanged: card.dragging = dragging
                            z: dragging ? 10 : (ipc.floating ? 2 : 1)
                            scale: ma.containsMouse && !dragging ? 1.02 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.fast } }

                            ClippingRectangle {
                                anchors.fill: parent
                                radius: 8
                                color: Theme.card
                                border.width: ma.containsMouse ? 1 : 0
                                border.color: Theme.fg
                                ScreencopyView {
                                    id: copy
                                    anchors.fill: parent
                                    captureSource: thumb.modelData.wayland
                                    live: true
                                }
                                IconImage {
                                    visible: !copy.hasContent
                                    anchors.centerIn: parent
                                    implicitSize: Math.min(parent.width, parent.height) * 0.4
                                    source: Ui.icon(thumb.ipc.class)
                                }
                            }

                            MouseArea {
                                id: ma
                                anchors.fill: parent
                                hoverEnabled: true
                                drag.target: thumb
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                onClicked: m => {
                                    const addr = "address:0x" + thumb.modelData.address
                                    if (m.button === Qt.MiddleButton) {
                                        Ui.hypr(`hl.dsp.window.close({ window = "${addr}" })`)
                                        return
                                    }
                                    Ui.hypr(`hl.dsp.focus({ window = "${addr}" })`)
                                    root.hide()
                                }
                                onPositionChanged: if (drag.active) win.hoverAt(thumb)
                                onReleased: {
                                    if (!drag.active) return
                                    const to = win.cardAt(thumb)
                                    win.hoverAt(null)
                                    if (to && to !== card) {
                                        const addr = "address:0x" + thumb.modelData.address
                                        Ui.hypr(`hl.dsp.window.move({ workspace = ${to.target()}, follow = false, window = "${addr}" })`)
                                        refresh.restart()
                                    }
                                    thumb.x = Qt.binding(() => thumb.bx)
                                    thumb.y = Qt.binding(() => thumb.by)
                                }
                            }
                        }
                    }
                }
                Caps {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: card.isNew ? "New" : card.modelData.name
                    color: card.current ? Theme.fg : Theme.dim
                }
            }

            Timer { id: refresh; interval: 120; onTriggered: { Hyprland.refreshWorkspaces(); Hyprland.refreshToplevels() } }

            function cardAt(item) {
                const p = item.mapToItem(grid, item.width / 2, item.height / 2)
                const c = grid.childAt(p.x, p.y)
                return c && c.target ? c : null
            }
            function hoverAt(item) {
                const target = item ? cardAt(item) : null
                for (let i = 0; i < grid.children.length; i++) {
                    const c = grid.children[i]
                    if (c.target) c.dropHover = c === target
                }
            }
        }
    }
}
