pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// Captures : zone ou fenêtre sur l'écran figé, écran entier, fenêtre active,
// et enregistrement d'une zone (wf-recorder). Toujours copiées, enregistrées
// dans ~/Pictures/screenshots avec save.
Scope {
    id: root
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property string frozen: runtime + "/dot-frozen.png"
    readonly property string dir: Quickshell.env("HOME") + "/Pictures/screenshots"
    readonly property string videos: Quickshell.env("HOME") + "/Videos"

    property bool picking: false
    property bool live: false
    property bool save: false
    property bool record: false
    property string screenName: ""

    function stamp() { return Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") }
    function out() { return save ? `${dir}/${stamp()}.png` : `${runtime}/dot-shot.png` }
    function q(s) { return "'" + s.replace(/'/g, "'\\''") + "'" }

    // Copie, notifie avec l'aperçu.
    function finish(cmd, file) {
        Ui.sh(`mkdir -p ${q(dir)} && ${cmd} && wl-copy -t image/png < ${q(file)} && `
            + `notify-send -a Screenshot -h string:image-path:${q(file)} 'Screenshot copied' ${q(save ? file.replace(dir + "/", "") : "Clipboard")}`)
    }

    function take(mode, keep) {
        if (picking) { picking = false; return }
        if (mode === "record" && Ui.recording) { recorder.signal(2); return }
        save = keep
        record = mode === "record"
        screenName = Ui.focusedScreen
        Ui.close()
        const mon = Hyprland.focusedMonitor
        if (mode === "screen") {
            const f = out()
            finish(`grim -o ${q(screenName)} ${q(f)}`, f)
        } else if (mode === "window") {
            const w = Hyprland.activeToplevel ? Hyprland.activeToplevel.lastIpcObject : null
            if (!w || !w.at) return
            const f = out()
            finish(`grim -g ${q(`${w.at[0]},${w.at[1]} ${w.size[0]}x${w.size[1]}`)} ${q(f)}`, f)
        } else if (record) {
            live = true
            picking = true
        } else {
            live = false
            freezer.running = true
        }
    }

    Process {
        id: freezer
        command: ["grim", "-o", root.screenName, root.frozen]
        onExited: code => { if (code === 0) root.picking = true }
    }

    Process {
        id: recorder
        property string file
        onRunningChanged: Ui.recording = running
        onExited: Ui.sh(`notify-send -a Recorder 'Recording saved' ${root.q(file.replace(root.videos + "/", ""))}`)
    }

    // Sélection : rect logique local à l'écran.
    function done(r, scr, mon) {
        picking = false
        if (r.width < 4 || r.height < 4) return
        if (record) {
            const g = `${Math.round(mon.x + r.x)},${Math.round(mon.y + r.y)} ${Math.round(r.width)}x${Math.round(r.height)}`
            recorder.file = `${videos}/${stamp()}.mp4`
            recorder.command = ["sh", "-c", `mkdir -p ${q(videos)} && exec wf-recorder -g ${q(g)} -f ${q(recorder.file)}`]
            recorder.running = true
            return
        }
        const f = out()
        const k = r.k
        const crop = `crop=${Math.round(r.width * k)}:${Math.round(r.height * k)}:${Math.round(r.x * k)}:${Math.round(r.y * k)}`
        finish(`ffmpeg -loglevel error -y -i ${q(frozen)} -vf ${crop} ${q(f)}`, f)
    }

    LazyLoader {
        active: root.picking

        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === root.screenName) ?? Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "dot-screenshot"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            readonly property HyprlandMonitor monitor: Hyprland.monitors.values.find(m => m.name === root.screenName) ?? null
            // Fenêtres visibles, de la plus récemment active à la plus ancienne.
            readonly property var windows: Hyprland.toplevels.values
                .map(t => t.lastIpcObject)
                .filter(o => o && o.at && monitor && o.workspace && o.workspace.id === monitor.activeWorkspace?.id)
                .sort((a, b) => a.focusHistoryID - b.focusHistoryID)
                .map(o => Qt.rect(o.at[0] - monitor.x, o.at[1] - monitor.y, o.size[0], o.size[1]))

            property point start
            property bool dragging: false
            property rect sel: Qt.rect(0, 0, 0, 0)
            property rect hover: Qt.rect(0, 0, width, height)
            readonly property rect shown: dragging ? sel : hover

            Component.onCompleted: Hyprland.refreshToplevels()

            function windowAt(x, y) {
                return windows.find(r => x >= r.x && y >= r.y && x < r.x + r.width && y < r.y + r.height)
                    ?? Qt.rect(0, 0, width, height)
            }
            function finish(r) {
                const k = img.sourceSize.width > 0 ? img.sourceSize.width / width : 1
                root.done({ x: r.x, y: r.y, width: r.width, height: r.height, k: k }, win.screen, monitor)
            }

            Image {
                id: img
                anchors.fill: parent
                visible: !root.live
                source: root.live ? "" : "file://" + root.frozen
                cache: false
            }

            // Voile autour de la sélection.
            component Shade: Rectangle { color: "#000000"; opacity: 0.55 }
            Shade { x: 0; y: 0; width: parent.width; height: win.shown.y }
            Shade { x: 0; y: win.shown.y + win.shown.height; width: parent.width; height: parent.height - y }
            Shade { x: 0; y: win.shown.y; width: win.shown.x; height: win.shown.height }
            Shade { x: win.shown.x + win.shown.width; y: win.shown.y; width: parent.width - x; height: win.shown.height }

            Rectangle {
                x: win.shown.x; y: win.shown.y
                width: win.shown.width; height: win.shown.height
                color: "transparent"
                border.width: 1
                border.color: root.record ? Theme.red : Theme.fg
                Behavior on x { enabled: !win.dragging; NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: !win.dragging; NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                Behavior on width { enabled: !win.dragging; NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                Behavior on height { enabled: !win.dragging; NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }

                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: 7; height: 7; radius: 3.5
                        color: root.record ? Theme.red : Theme.fg
                        x: (index % 2 ? parent.width : 0) - 3.5
                        y: (index > 1 ? parent.height : 0) - 3.5
                    }
                }
                Rectangle {
                    anchors { top: parent.bottom; topMargin: 10; horizontalCenter: parent.horizontalCenter }
                    visible: parent.height < win.height - 60
                    width: size.implicitWidth + 20; height: 24; radius: 12
                    color: Theme.bg
                    Caps {
                        id: size
                        anchors.centerIn: parent
                        text: (root.record ? "● rec  " : "") + Math.round(win.shown.width) + " × " + Math.round(win.shown.height)
                        color: Theme.fg
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                focus: true
                cursorShape: Qt.CrossCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                Keys.onEscapePressed: root.picking = false
                onPositionChanged: m => {
                    if (pressed) {
                        if (!win.dragging && Math.hypot(m.x - win.start.x, m.y - win.start.y) > 4) win.dragging = true
                        win.sel = Qt.rect(Math.min(m.x, win.start.x), Math.min(m.y, win.start.y),
                            Math.abs(m.x - win.start.x), Math.abs(m.y - win.start.y))
                    } else {
                        win.hover = win.windowAt(m.x, m.y)
                    }
                }
                onPressed: m => {
                    if (m.button === Qt.RightButton) { root.picking = false; return }
                    win.start = Qt.point(m.x, m.y)
                }
                onReleased: m => {
                    if (m.button !== Qt.LeftButton) return
                    win.finish(win.dragging ? win.sel : win.windowAt(m.x, m.y))
                }
            }
        }
    }
}
