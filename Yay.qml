pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// yay (packages.py), et le mot de passe, gardé un quart d'heure en mémoire et nulle part ailleurs.
Singleton {
    id: root
    property var updates: []
    property var installed: []
    property var found: []
    property string query: ""  // ce que found montre
    property string error: ""
    property date checked: new Date(NaN)
    readonly property bool checking: check.running
    readonly property bool searching: look.running || wait.running

    // ── Ce qui tourne ───────────────────────────────────────────────────────
    property string what: "" // "" | update | install | remove : la dernière chose lancée
    property string target: ""
    property bool running: false
    property int code: 0 // 101 : mauvais mot de passe
    property var log: []
    property int step: 0
    property int steps: 0

    property string password: ""
    onPasswordChanged: if (password) forget.restart()
    Timer { id: forget; interval: 15 * 60 * 1000; onTriggered: if (root.running) restart(); else root.password = "" }
    Connections { target: Ui; function onLockedChanged() { if (Ui.locked) root.password = "" } }

    function run(w, t) {
        if (running) return
        begin(w, t || "")
        job.command = script("run", w).concat(t ? [t] : [])
        job.typing = true
        job.running = true
    }
    function begin(w, t) { what = w; target = t; code = -1; log = []; step = steps = 0; running = true }
    function stop() { Quickshell.execDetached(script("stop")) }
    function dismiss() { what = "" }
    function script(...args) { return ["python3", Quickshell.shellPath("packages.py"), ...args] }

    // Ouvrir la fenêtre : tout relire, et reprendre ce qui tournait avant un rechargement de Dot.
    function refresh() {
        error = ""
        if (!check.running) check.running = true
        if (!list.running) list.running = true
        if (!running && !job.running) { job.command = script("follow"); job.typing = false; job.running = true }
    }
    // Ce qui partirait avec ce paquet : la réponse arrive par costed().
    signal costed(string name, var others, string refused)
    function removal(name) { cost.running = false; cost.of = name; cost.command = script("removal", name); cost.running = true }
    function search(q) {
        q = q.trim()
        wanted = q
        if (q.length < 2) { wait.stop(); found = []; query = "" }
        else wait.restart()
    }
    property string wanted: ""
    Timer {
        id: wait
        interval: 350
        onTriggered: { look.running = false; look.asked = root.wanted; look.command = root.script("search", root.wanted); look.running = true }
    }

    component Ask: Process {
        id: ask
        signal answer(var d)
        stdout: StdioCollector {
            onStreamFinished: {
                let d
                try { d = JSON.parse(text) } catch (e) { return }
                if (d.error) root.error = d.error
                ask.answer(d)
            }
        }
    }
    Ask { id: check; command: root.script("updates"); onAnswer: d => { root.updates = d.rows; root.checked = new Date() } }
    Ask { id: cost; property string of; onAnswer: d => root.costed(of, d.rows, d.refused || "") }
    Ask { id: list; command: root.script("installed"); onAnswer: d => root.installed = d.rows }
    Ask { id: look; property string asked; onAnswer: d => { if (asked === root.wanted) { root.found = d.rows; root.query = asked } } }

    Process {
        id: job
        property bool typing: false
        stdinEnabled: true
        onStarted: if (typing) write(root.password + "\n")
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("{")) {
                    let d
                    try { d = JSON.parse(line) } catch (e) { return }
                    if (d.what !== undefined) { if (!root.running) root.begin(d.what, d.target || "") }
                    else if (d.done !== undefined) root.code = d.done
                    return
                }
                const n = line.match(/^\(\s*(\d+)\/(\d+)\)/)
                if (n) { root.step = +n[1]; root.steps = +n[2] }
                root.log = root.log.concat([line]).slice(-400)
            }
        }
        onExited: {
            if (!root.running) return
            root.running = false
            if (root.code === 101) root.password = ""
            root.look_again()
        }
    }
    function look_again() {
        if (!check.running) check.running = true
        if (!list.running) list.running = true
        if (wanted.length >= 2) wait.restart()
    }
}
