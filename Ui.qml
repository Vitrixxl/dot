pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire

// L'état partagé du shell : ce que l'îlot montre, où, et les services.
Singleton {
    id: ui

    // ── Îlot ────────────────────────────────────────────────────────────────
    // "" | launcher | control | power | clipboard
    property string mode: ""
    property string page: "main"
    property string screen: ""
    readonly property string focusedScreen: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""

    function open(m, pg) {
        screen = focusedScreen
        page = pg || "main"
        mode = m
    }
    function toggle(m, pg) {
        if (mode === m && screen === focusedScreen && (!pg || page === pg)) close()
        else open(m, pg)
    }
    function close() { mode = "" }

    // ── Autres surfaces ─────────────────────────────────────────────────────
    property bool locked: false
    property bool overview: false
    property bool recording: false
    property bool phone: false // le téléphone est aux commandes
    property bool monitorWindow: false
    property bool packagesWindow: false
    // Le moniteur et les paquets sont de vraies fenêtres : ouvertes ailleurs, on y va.
    function monitor() {
        close()
        if (monitorWindow) hypr('hl.dsp.focus({ window = "title:^Monitor$" })')
        else monitorWindow = true
    }
    function packages() {
        close()
        if (packagesWindow) hypr('hl.dsp.focus({ window = "title:^Packages$" })')
        else packagesWindow = true
    }

    // Chemin d'icône du thème, "" si absente (on dessine alors un repli).
    function icon(name) { return name ? Quickshell.iconPath(name, true) : "" }
    function hypr(lua) { Hyprland.dispatch(lua) }
    function run(argv) { Quickshell.execDetached(argv) }
    function sh(cmd) { Quickshell.execDetached(["sh", "-c", cmd]) }

    // ── Réglages persistants ────────────────────────────────────────────────
    property alias dnd: st.dnd
    property alias nightLight: st.nightLight
    property alias launches: st.launches

    FileView {
        path: Quickshell.statePath("state.json")
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter() }
        JsonAdapter {
            id: st
            property bool dnd: false
            property bool nightLight: false
            property var launches: ({})
        }
    }

    // La lumière nocturne vit tant que le processus tourne.
    Process {
        running: ui.nightLight
        command: ["hyprsunset", "-t", "4200"]
    }

    // ── OSD ─────────────────────────────────────────────────────────────────
    property string osdKind: ""
    property real osdValue: 0
    property bool osdShown: false
    function osd(kind, value) {
        osdKind = kind
        osdValue = value
        osdShown = true
        osdTimer.restart()
    }
    Timer { id: osdTimer; interval: 1500; onTriggered: ui.osdShown = false }

    // ── Son ─────────────────────────────────────────────────────────────────
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [ui.sink, ui.source] }

    // Pas d'OSD pendant le démarrage ni au changement de sortie.
    property bool audioSettled: false
    onSinkChanged: { audioSettled = false; settle.restart() }
    Timer { id: settle; interval: 800; running: true; onTriggered: ui.audioSettled = true }
    Connections {
        target: ui.sink ? ui.sink.audio : null
        function onVolumeChanged() { if (ui.audioSettled) ui.osd("volume", ui.sink.audio.volume) }
        function onMutedChanged() { if (ui.audioSettled) ui.osd("volume", ui.sink.audio.muted ? 0 : ui.sink.audio.volume) }
    }

    // ── Luminosité (brightnessctl ; sysfs ne notifie pas) ──────────────────
    property real brightness: 0.5
    Process {
        running: true
        command: ["brightnessctl", "-m", "--class=backlight"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(",")
                if (p.length > 3) ui.brightness = parseInt(p[3]) / 100
            }
        }
    }
    function setBrightness(v) {
        brightness = Math.max(0.01, Math.min(1, v))
        run(["brightnessctl", "-q", "--class=backlight", "set", Math.round(brightness * 100) + "%"])
    }
    function stepBrightness(d) {
        setBrightness(brightness + d)
        osd("brightness", brightness)
    }

    // ── Notifications ───────────────────────────────────────────────────────
    property Notification popup: null
    property bool popupHeld: false
    readonly property var notifications: server.trackedNotifications.values

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        actionsSupported: true
        imageSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        onNotification: n => {
            n.tracked = true
            if (n.lastGeneration) return // déjà vue avant un rechargement
            if (!ui.dnd || n.urgency === NotificationUrgency.Critical) {
                ui.popup = n
                popupTimer.restart()
            }
        }
    }
    Timer {
        id: popupTimer
        interval: ui.popup && ui.popup.urgency === NotificationUrgency.Critical ? 10000 : 5000
        running: ui.popup !== null && !ui.popupHeld
        onTriggered: ui.popup = null
    }
    function clearNotifications() {
        popup = null
        for (const n of server.trackedNotifications.values.slice()) n.dismiss()
    }
    function activate(n) {
        const def = n.actions.find(a => a.identifier === "default")
        if (def) def.invoke()
        else if (n.desktopEntry) {
            const e = DesktopEntries.byId(n.desktopEntry)
            if (e) e.execute()
        }
        if (!n.resident) n.dismiss()
        if (popup === n) popup = null
    }
}
