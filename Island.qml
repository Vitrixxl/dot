pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import Quickshell.Services.Notifications

// L'îlot : une seule surface qui se déforme pour tout montrer.
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData

    anchors { top: true; left: true; right: true }
    implicitHeight: modelData.height
    exclusiveZone: Theme.reserve
    color: "transparent"
    // Ouvert, toute la surface prend les clics : un clic à côté ferme.
    mask: Region { item: win.here ? catcher : pill }

    WlrLayershell.namespace: "dot-island"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: here ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property string name: modelData.name
    readonly property bool here: Ui.mode !== "" && Ui.screen === name
    readonly property bool focusedHere: Ui.focusedScreen === name
    readonly property string view: here ? Ui.mode
        : focusedHere && Ui.osdShown ? "osd"
        : focusedHere && Ui.popup ? "notif"
        : "idle"

    // La barre devient le centre de contrôle : 0 en barre, 1 en panneau. Ses éléments y voyagent.
    property real dock: 0
    onViewChanged: if (view === "control") dock = 1; else if (view === "idle") dock = 0
    Behavior on dock { NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
    function px(v) { return Math.round(v * dots.dpr) / dots.dpr } // sur un pixel de l'écran : net à l'arrivée
    function go(a, b) { return px(a) + (px(b) - px(a)) * dock }

    readonly property MprisPlayer player: {
        const ps = Mpris.players.values
        return ps.find(p => p.isPlaying) || ps[0] || null
    }

    MouseArea {
        id: catcher
        anchors.fill: parent
        enabled: win.here
        acceptedButtons: Qt.AllButtons
        onPressed: Ui.close()
    }

    Rectangle {
        id: pill
        readonly property Item cur: [idle, osdPage, notifPage, launcher, control, power, clipboard]
            .find(p => p.on)?.item ?? null
        readonly property real w: cur ? Math.ceil(cur.implicitWidth / 2) * 2 : 160 // pair : centré pile
        readonly property real h: cur ? cur.implicitHeight : Theme.islandH

        x: (win.width - width) / 2
        y: Theme.islandTop
        width: w
        height: h
        radius: Math.min(height / 2, 26)
        color: Theme.bg
        border.width: 1.6 // 2 pixels à l'échelle 1,25
        border.color: "#3a3a3d"
        clip: true

        Behavior on width { NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        Behavior on height { NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        Behavior on radius { NumberAnimation { duration: Theme.med } }

        // Calé sur l'écran, pas sur l'îlot : sa largeur s'anime, et l'arrondi ferait sauter le contenu d'un pixel.
        FocusScope {
            x: -pill.x
            width: win.width
            height: pill.height
            focus: win.here
            Keys.onEscapePressed: Ui.close()

            Page { id: idle; name: "idle"; sourceComponent: IdleRow {} }
            Page { id: osdPage; name: "osd"; sourceComponent: OsdView {} }
            Page { id: notifPage; name: "notif"; sourceComponent: NotifView {} }
            Page { id: launcher; name: "launcher"; sourceComponent: Launcher {} }
            Page { id: control; name: "control"; sourceComponent: Control { screenName: win.name } }
            Page { id: power; name: "power"; sourceComponent: Power {} }
            Page { id: clipboard; name: "clipboard"; sourceComponent: Clipboard {} }

            // Les éléments de la barre, par-dessus les pages : les mêmes au repos et dans le panneau.
            Item {
                id: bar
                readonly property real barW: spaces.width + 12 + 64 + 12 + status.width + 28
                readonly property real barLeft: Math.round((win.width - barW) / 2) + 14
                readonly property real dockLeft: Math.round((win.width - 420) / 2) + 18
                // y dans l'îlot, calé sur les pixels de l'écran
                function down(a, b) { return win.go(Theme.islandTop + a, Theme.islandTop + b) - Theme.islandTop }
                opacity: win.view === "idle" || win.view === "control" && Ui.page === "main" ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.med; easing.type: Easing.InOutQuad } }

                Workspaces {
                    id: spaces
                    x: win.go(bar.barLeft, bar.dockLeft)
                    y: bar.down((Theme.islandH - height) / 2, 22)
                }
                DotClock {
                    id: dots
                    pitch: 2; toPitch: 5; grow: win.dock
                    x: win.go(bar.barLeft + spaces.width + 12, bar.dockLeft)
                    y: bar.down((Theme.islandH - from.step * 6 - from.dot) / 2, 44)
                }
                Status {
                    id: status
                    x: win.go(bar.barLeft + spaces.width + 12 + 64 + 12, bar.dockLeft + 384 - width)
                    y: bar.down((Theme.islandH - height) / 2, 25 - height / 2)
                }
            }
        }
    }

    // Une vue de l'îlot : chargée tant qu'elle est visible ou s'efface.
    component Page: Loader {
        id: page
        required property string name
        readonly property bool on: win.view === name
        active: on || opacity > 0
        opacity: 0
        focus: on
        x: Math.round((win.width - width) / 2)
        // Il arrive quand l'îlot s'ouvre, et part avant qu'il se referme. Pas de Behavior :
        // ses durées se calculeraient avant que « on » ait changé.
        Component.onCompleted: opacity = on ? 1 : 0
        onOnChanged: {
            wait.duration = on ? Theme.fast / 2 : 0
            fade.to = on ? 1 : 0
            fade.duration = on ? Theme.med : Theme.fast * 0.75
            show.restart()
        }
        SequentialAnimation {
            id: show
            PauseAnimation { id: wait }
            NumberAnimation { id: fade; target: page; property: "opacity"; easing.type: Easing.OutQuad }
        }
    }

    // ── Repos : la place des espaces, de l'heure et de l'état ───────────────
    component IdleRow: Item {
        implicitWidth: bar.barW
        implicitHeight: Theme.islandH
        TapHandler { onTapped: Ui.toggle("control") }
    }

    component Workspaces: Row {
        spacing: 4
        Repeater {
            model: Hyprland.workspaces.values
                .filter(w => w.id > 0 && w.monitor && w.monitor.name === win.name)
                .sort((a, b) => a.id - b.id)
            Rectangle {
                required property HyprlandWorkspace modelData
                anchors.verticalCenter: parent.verticalCenter
                height: 5.6
                width: modelData.active ? 18.4 : 5.6
                radius: 2.8
                color: modelData.urgent ? Theme.red : modelData.active ? Theme.fg : Theme.faint
                Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emph } }
                Behavior on color { ColorAnimation { duration: Theme.med } }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    onClicked: Ui.hypr(`hl.dsp.focus({ workspace = ${parent.modelData.id} })`)
                }
            }
        }
    }

    // Seulement ce qui demande l'attention : rien quand tout va bien.
    component Status: Row {
        spacing: 6
        readonly property var bat: UPower.displayDevice
        readonly property bool low: bat && bat.isLaptopBattery && UPower.onBattery && bat.percentage < 0.2

        Rectangle {
            visible: Ui.recording
            width: 8; height: 8; radius: 4
            color: Theme.red
            anchors.verticalCenter: parent.verticalCenter
            SequentialAnimation on opacity {
                running: Ui.recording; loops: Animation.Infinite
                NumberAnimation { to: 0.25; duration: 700 }
                NumberAnimation { to: 1; duration: 700 }
            }
        }
        DotText {
            visible: parent.low
            text: Math.round(parent.bat.percentage * 100)
            font.pixelSize: 15
            color: Theme.red
            anchors.verticalCenter: parent.verticalCenter
        }
        Icon {
            visible: Ui.phone
            text: "smartphone"; size: 14
            anchors.verticalCenter: parent.verticalCenter
        }
        EqBars { visible: win.player && win.player.isPlaying; anchors.verticalCenter: parent.verticalCenter }
        Icon {
            visible: Ui.dnd
            text: "do_not_disturb_on"; size: 14; color: Theme.dim
            anchors.verticalCenter: parent.verticalCenter
        }
        Rectangle {
            visible: !Ui.dnd && Ui.notifications.length > 0
            width: 5.6; height: 5.6; radius: 2.8
            color: Theme.red
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // Trois points qui dansent pendant la lecture. Hauteur fixe et centrage sans
    // arrondi au pixel : sinon ils sautent d'un pixel à chaque image.
    component EqBars: Row {
        spacing: 2
        height: 12
        Repeater {
            model: 3
            Rectangle {
                required property int index
                width: 3; radius: 1.5
                height: 4
                y: (12 - height) / 2
                color: Theme.fg
                SequentialAnimation on height {
                    id: dance
                    readonly property int beat: [520, 680, 590][index]
                    loops: Animation.Infinite
                    running: win.player && win.player.isPlaying
                    NumberAnimation { to: 12; duration: dance.beat; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 4; duration: dance.beat; easing.type: Easing.InOutSine }
                }
            }
        }
    }

    // ── OSD ─────────────────────────────────────────────────────────────────
    component OsdView: Item {
        id: osdv
        implicitWidth: 300
        implicitHeight: 38
        readonly property bool muted: Ui.osdKind === "volume" && Ui.sink && Ui.sink.audio.muted
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14; anchors.rightMargin: 16
            spacing: 12
            Icon {
                text: Ui.osdKind === "brightness" ? "light_mode"
                    : osdv.muted || Ui.osdValue === 0 ? "volume_off"
                    : Ui.osdValue < 0.5 ? "volume_down" : "volume_up"
                size: 18
            }
            DotBar {
                Layout.fillWidth: true
                value: osdv.muted ? 0 : Ui.osdValue
            }
            DotText {
                Layout.preferredWidth: 30
                horizontalAlignment: Text.AlignRight
                text: Math.round((osdv.muted ? 0 : Ui.osdValue) * 100)
                font.pixelSize: 17
                color: Theme.fg
            }
        }
    }

    // ── Notification entrante ───────────────────────────────────────────────
    component NotifView: Item {
        id: nv
        readonly property Notification n: Ui.popup
        implicitWidth: 420
        implicitHeight: Math.max(72, card.implicitHeight + 28)

        HoverHandler { onHoveredChanged: Ui.popupHeld = hovered }
        TapHandler { onTapped: if (nv.n) Ui.activate(nv.n) }

        NotifCard {
            id: card
            n: nv.n
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
        }
    }
}
