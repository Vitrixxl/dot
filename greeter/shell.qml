pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

// Greeter Dot pour greetd, lancé dans cage (voir install.sh).
// Taper le mot de passe, Entrée. ↑↓ : utilisateur, Tab : session.
// Hors greetd (essai), le mot de passe est « dot ».
ShellRoot {
    id: root
    property var users: []
    property var sessions: []
    property int userIdx: 0
    property int sessionIdx: 0
    property string buffer: ""
    property string message: ""
    property bool failed: false
    property bool busy: false
    property bool leaving: false
    readonly property bool demo: !Greetd.available
    readonly property var user: users[userIdx] ?? null
    readonly property var session: sessions[sessionIdx] ?? null

    // Dernier utilisateur et dernière session, retenus d'une fois sur l'autre.
    FileView {
        path: Quickshell.statePath("greeter.json")
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter() }
        JsonAdapter {
            id: last
            property string user: ""
            property string session: ""
        }
    }

    FileView {
        path: "/etc/passwd"
        onLoaded: {
            root.users = text().split("\n").map(l => l.split(":"))
                .filter(p => p.length > 6 && +p[2] >= 1000 && +p[2] < 60000 && !/(nologin|false)$/.test(p[6]))
                .map(p => ({ name: p[0], full: p[4].split(",")[0] || p[0] }))
            root.userIdx = Math.max(0, root.users.findIndex(u => u.name === last.user))
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "for f in /usr/share/wayland-sessions/*.desktop; do "
            + "printf '%s\\t%s\\n' \"$(grep -m1 '^Name=' \"$f\" | cut -d= -f2-)\" \"$(grep -m1 '^Exec=' \"$f\" | cut -d= -f2-)\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.sessions = text.split("\n").filter(l => l.includes("\t"))
                    .map(l => ({ name: l.split("\t")[0], exec: l.split("\t")[1] }))
                const remembered = root.sessions.findIndex(s => s.name === last.session)
                root.sessionIdx = Math.max(0, remembered >= 0 ? remembered : root.sessions.findIndex(s => s.name === "Hyprland"))
            }
        }
    }

    function submit() {
        if (busy || !user || !buffer) return
        failed = false
        message = ""
        busy = true
        if (demo) { demoCheck.start(); return }
        Greetd.createSession(user.name)
    }
    function fail(text) {
        busy = false
        failed = true
        buffer = ""
        message = text
    }
    function launch() {
        last.user = user.name
        last.session = session ? session.name : ""
        leaving = true
        launcher.start()
    }

    Timer {
        id: demoCheck
        interval: 400
        onTriggered: root.buffer === "dot" ? root.launch() : root.fail("Wrong password")
    }
    Timer {
        id: launcher
        interval: Theme.slow
        onTriggered: {
            if (root.demo) { Qt.quit(); return }
            const cmd = root.session ? root.session.exec.split(/\s+/).filter(x => x) : ["start-hyprland"]
            Greetd.launch(cmd)
        }
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) Greetd.respond(root.buffer)
            else if (error) root.message = message
        }
        function onAuthFailure(message) { root.fail("Wrong password") }
        function onReadyToLaunch() { root.launch() }
        function onError(error) { root.fail(error) }
    }

    FloatingWindow {
        id: win
        color: Theme.bg
        implicitWidth: 1280
        implicitHeight: 800
        title: "Dot greeter"

        Item {
            id: view
            anchors.fill: parent
            focus: true
            opacity: 0
            Component.onCompleted: opacity = Qt.binding(() => root.leaving ? 0 : 1)
            Behavior on opacity { NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emph } }

            Keys.onPressed: e => {
                const n = root.users.length
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.submit()
                else if (root.busy) return
                else if (e.key === Qt.Key_Backspace) root.buffer = (e.modifiers & Qt.ControlModifier) ? "" : root.buffer.slice(0, -1)
                else if (e.key === Qt.Key_Escape) root.buffer = ""
                else if (e.key === Qt.Key_Up && n) { root.userIdx = (root.userIdx + n - 1) % n; root.buffer = "" }
                else if (e.key === Qt.Key_Down && n) { root.userIdx = (root.userIdx + 1) % n; root.buffer = "" }
                else if (e.key === Qt.Key_Tab && root.sessions.length) root.sessionIdx = (root.sessionIdx + 1) % root.sessions.length
                else if (e.text && e.text.charCodeAt(0) >= 32) { root.buffer += e.text; root.failed = false; root.message = "" }
                e.accepted = true
            }

            DotGrid { anchors.fill: parent }

            Column {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -parent.height * 0.08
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

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: parent.height * 0.14
                spacing: 18

                // Utilisateur : un clic (ou ↑↓) passe au suivant.
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10
                    Rectangle {
                        width: 34; height: 34; radius: 17
                        color: Theme.card
                        anchors.verticalCenter: parent.verticalCenter
                        DotText {
                            anchors.centerIn: parent
                            text: root.user ? root.user.full.charAt(0).toUpperCase() : ""
                            font.pixelSize: 22
                            color: Theme.red
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.user ? root.user.full : ""
                        font.family: Theme.sans; font.pixelSize: 17; font.weight: Font.Medium
                        color: Theme.fg
                    }
                    Icon {
                        visible: root.users.length > 1
                        anchors.verticalCenter: parent.verticalCenter
                        text: "unfold_more"; size: 16; color: Theme.dim
                    }
                    TapHandler {
                        onTapped: if (root.users.length > 1) { root.userIdx = (root.userIdx + 1) % root.users.length; root.buffer = "" }
                    }
                }

                // Le mot de passe : un point par caractère.
                Rectangle {
                    id: field
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(240, dots.implicitWidth + 56)
                    height: 52
                    radius: 26
                    color: Theme.surface
                    border.width: 1
                    border.color: root.failed ? Theme.red : Theme.line
                    Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: Theme.med } }

                    Row {
                        id: dots
                        anchors.centerIn: parent
                        spacing: 8
                        Repeater {
                            model: root.buffer.length
                            Rectangle {
                                width: 8; height: 8; radius: 4
                                color: root.busy ? Theme.dim : Theme.fg
                                scale: 0
                                Component.onCompleted: scale = 1
                                Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
                            }
                        }
                    }
                    Caps {
                        visible: !root.buffer.length
                        anchors.centerIn: parent
                        text: root.message || "Type your password"
                        color: root.failed ? Theme.red : Theme.faint
                    }
                    SequentialAnimation {
                        id: shake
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
            }

            // Session, en bas à gauche : un clic (ou Tab) passe à la suivante.
            Row {
                anchors { left: parent.left; bottom: parent.bottom; margins: 32 }
                spacing: 8
                Icon { text: "desktop_windows"; size: 16; color: Theme.dim; anchors.verticalCenter: parent.verticalCenter }
                Caps {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.session ? root.session.name : "Hyprland"
                    color: Theme.fg
                }
                TapHandler { onTapped: if (root.sessions.length) root.sessionIdx = (root.sessionIdx + 1) % root.sessions.length }
            }

            // Alimentation, en bas à droite.
            Row {
                anchors { right: parent.right; bottom: parent.bottom; margins: 24 }
                spacing: 6
                IconButton { icon: "restart_alt"; size: 40; tint: Theme.dim; onClicked: Quickshell.execDetached(["systemctl", "reboot"]) }
                IconButton { icon: "power_settings_new"; size: 40; tint: Theme.dim; onClicked: Quickshell.execDetached(["systemctl", "poweroff"]) }
            }
        }
    }
}
