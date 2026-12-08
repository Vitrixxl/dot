pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// L'état du PC. Rien ne tourne tant que personne ne regarde.
Singleton {
    id: root
    property int viewers: 0
    property var now: null
    property var past: ({}) // les courbes : cpu, gpu, mem, down, up, et une par cœur
    property var procs: []
    signal done(var result) // la réponse à send()

    function push(key, v) { past[key] = (past[key] || []).concat([v]).slice(-200) }
    function size(b) {
        const u = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        while (b >= 1000 && i < 4) { b /= 1024; i++ }
        return (b < 10 && i > 2 ? b.toFixed(1) : Math.round(b)) + " " + u[i]
    }
    // TERM (demander de quitter), KILL (forcer), STOP (geler), CONT (reprendre)
    function send(sig, list) { proc.write(sig + " " + list.map(p => p.pid + ":" + p.start).join(" ") + "\n") }

    onViewersChanged: if (viewers === 0) { now = null; past = {}; procs = [] }

    Process {
        id: proc
        running: root.viewers > 0
        stdinEnabled: true
        command: ["python3", Quickshell.shellPath("monitor.py")]
        stdout: SplitParser {
            onRead: line => {
                let d
                try { d = JSON.parse(line) } catch (e) { return }
                if (d.done) { root.done(d.done); return }
                // Lissé, pour que la liste ne saute pas sans arrêt.
                const was = {}
                for (const p of root.procs) was[p.pid] = p
                for (const p of d.procs) {
                    const w = was[p.pid]
                    if (w && w.start === p.start) { p.cpu = (p.cpu + w.cpu) / 2; p.gpu = (p.gpu + w.gpu) / 2 }
                }
                if (!d.first) {
                    root.push("cpu", d.cpu)
                    root.push("gpu", Math.max(d.gpu && d.gpu.use || 0, d.igpu))
                    root.push("mem", d.mem[0] / d.mem[1])
                    root.push("down", d.net[0])
                    root.push("up", d.net[1])
                    d.cores.forEach((c, i) => root.push("core" + i, c.load))
                }
                root.procs = d.procs
                root.past = Object.assign({}, root.past)
                root.now = d
            }
        }
    }
}
