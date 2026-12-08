pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

// Ce qui se passe dans le PC : chaque cœur, la carte graphique, la mémoire, le réseau,
// les disques, et tous les processus, qu'on peut arrêter.
Rectangle {
    id: root
    signal quit()
    readonly property var s: Stats.now
    readonly property var card: s && s.gpu && !s.gpu.asleep ? s.gpu : null
    readonly property bool wide: width >= 1250 && height >= 900
    readonly property bool roomy: wide || height >= 820

    property string view: "list" // list | tree | apps
    property string sort: "cpu"
    property bool up: false // tri croissant
    property int first: 0
    property var rows: []
    property var sel: null // clé de la ligne choisie
    readonly property var cur: rows.find(r => r.key === sel) ?? null
    property var ask: null // { sig, row } : en attente de confirmation
    property string said: ""
    property double still: 0 // jusqu'à quand l'ordre ne bouge pas

    readonly property var sorts: ["pid", "name", "user", "threads", "mem", "gpu", "cpu"]
    readonly property var vital: ["Hyprland", "start-hyprland", "quickshell", "qs", "systemd", "dbus-broker", "dbus-broker-launch", "dbus-daemon", "greetd", "uwsm"]

    color: Theme.bg
    Component.onCompleted: { Stats.viewers++; keys.forceActiveFocus() }
    Component.onDestruction: Stats.viewers--

    function pct(v) { return v < 0.0005 ? "–" : v < 0.0995 ? (v * 100).toFixed(1) : Math.round(v * 100).toString() }
    function ago(sec) {
        const m = Math.floor(sec / 60), h = Math.floor(m / 60), d = Math.floor(h / 24)
        return d ? d + "d " + h % 24 + "h" : h ? h + "h " + m % 60 + "m" : m ? m + "m" : Math.floor(sec) + "s"
    }

    // ── La liste ────────────────────────────────────────────────────────────
    function build() {
        let list = Stats.procs.map(p => Object.assign({ key: p.pid, n: 1, depth: 0, all: p.pid > 2 ? [p] : [] }, p))
        if (view === "apps") {
            const by = {}
            for (const p of list) {
                const a = by[p.name]
                if (!a) { by[p.name] = Object.assign({}, p, { key: "app:" + p.name }); continue }
                a.all = a.all.concat(p.all)
                for (const k of ["n", "cpu", "mem", "threads"]) a[k] += p[k]
                a.gpu = Math.min(1, a.gpu + p.gpu)
                a.start = Math.min(a.start, p.start)
            }
            list = Object.values(by)
        }
        const words = find.text.toLowerCase().split(/\s+/).filter(w => w)
        if (words.length) list = list.filter(p => { const t = (p.name + " " + p.cmd + " " + p.pid + " " + p.user).toLowerCase(); return words.every(w => t.includes(w)) })

        const dir = up ? 1 : -1, text = sort === "name" || sort === "user"
        const order = v => (a, b) => dir * (text ? a[sort].localeCompare(b[sort]) : v(a) - v(b)) || b.mem - a.mem || a.pid - b.pid
        if (view === "tree" && !words.length) {
            const here = new Set(list.map(p => p.pid)), kids = {}
            for (const p of list) { const k = here.has(p.ppid) ? p.ppid : 0; (kids[k] = kids[k] || []).push(p) }
            // Une branche pèse ce que pèsent ses processus.
            const sum = p => p.sum = (kids[p.pid] || []).reduce((t, k) => t + sum(k), text ? 0 : p[sort])
            for (const p of kids[0] || []) sum(p)
            const out = [], walk = (pid, depth) => { for (const p of (kids[pid] || []).sort(order(sort === "pid" ? p => p.pid : p => p.sum))) { p.depth = depth; out.push(p); walk(p.pid, depth + 1) } }
            walk(0, 0)
            list = out
        } else if (Date.now() < still) {
            const rank = {}
            rows.forEach((r, i) => rank[r.key] = i)
            list.sort((a, b) => (rank[a.key] ?? 1e6) - (rank[b.key] ?? 1e6))
        } else list.sort(order(p => p[sort]))
        rows = list
        scroll(0)
    }
    function again() { still = 0; build() }
    function scroll(n) { first = Math.max(0, Math.min(rows.length - table.lines, first + n)) }
    function hold() { still = Date.now() + 3000 } // rien ne bouge sous la souris
    function move(n) {
        hold()
        const i = rows.findIndex(r => r.key === sel)
        const j = Math.max(0, Math.min(rows.length - 1, i < 0 && Math.abs(n) < 2 ? first : i + n))
        if (!rows[j]) return
        sel = rows[j].key
        if (j < first) first = j
        else if (j >= first + table.lines) first = j - table.lines + 1
    }
    function sortBy(k) {
        if (sort === k) up = !up
        else { sort = k; up = k === "name" || k === "user" || k === "pid" }
        first = 0
        again()
    }
    function setView(v) { view = v; sel = null; ask = null; first = 0; again() }

    // ── Arrêter ─────────────────────────────────────────────────────────────
    function propose(sig, row) {
        if (!row) return
        sel = row.key
        if (!row.all.length) { say("The kernel can't be stopped"); return }
        ask = { sig: sig, row: row }
    }
    function pause(row) {
        if (!row || !row.all.length) return
        if (row.state === "T") { pending = { sig: "CONT", row: row }; Stats.send("CONT", row.all) }
        else propose("STOP", row)
    }
    property var pending: null
    function confirm() {
        if (!ask) return
        pending = ask
        // Une appli a pu ouvrir d'autres processus pendant la question.
        const now = rows.find(r => r.key === ask.row.key)
        Stats.send(ask.sig, (now && now.start === ask.row.start ? now : ask.row).all)
        ask = null
    }
    function say(t) { said = t; hush.restart() }
    Timer { id: hush; interval: 4000; onTriggered: root.said = "" }
    Connections {
        target: Stats
        function onNowChanged() { root.build() }
        function onDone(r) {
            const p = root.pending, name = p ? p.row.name : ""
            root.say(r.ok ? ({ TERM: "Asked " + name + " to quit", KILL: name + " killed", STOP: name + " paused", CONT: name + " resumed" })[r.sig]
                : r.denied ? "Not allowed: " + name + " runs as " + (p ? p.row.user : "root") : name + " had already stopped")
        }
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            e.accepted = true
            const typing = find.activeFocus
            if (e.key === Qt.Key_Escape) {
                if (root.ask) root.ask = null
                else if (typing || find.text) { find.text = ""; keys.forceActiveFocus() }
                else root.sel = null
            } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                if (typing) { keys.forceActiveFocus(); if (root.rows[0]) root.move(0) } else root.confirm()
            } else if (e.key === Qt.Key_Down) { keys.forceActiveFocus(); root.ask = null; root.move(1) }
            else if (e.key === Qt.Key_Up) { keys.forceActiveFocus(); root.ask = null; root.move(-1) }
            else if (e.key === Qt.Key_PageDown) { root.ask = null; root.move(table.lines) }
            else if (e.key === Qt.Key_PageUp) { root.ask = null; root.move(-table.lines) }
            else if (typing || e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) e.accepted = false
            else if (e.key === Qt.Key_Home) root.move(-1e6)
            else if (e.key === Qt.Key_End) root.move(1e6)
            else if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) {
                const n = root.sorts.length
                root.sortBy(root.sorts[(root.sorts.indexOf(root.sort) + (e.key === Qt.Key_Right ? 1 : n - 1)) % n])
            } else if (e.text === "/" || e.text === "f") find.forceActiveFocus()
            else if (e.text === "t" || e.key === Qt.Key_Delete) root.propose("TERM", root.cur)
            else if (e.text === "k") root.propose("KILL", root.cur)
            else if (e.text === "p") root.pause(root.cur)
            else if (e.text === "e") root.setView(root.view === "tree" ? "list" : "tree")
            else if (e.text === "a") root.setView(root.view === "apps" ? "list" : "apps")
            else if (e.text === "r") root.sortBy(root.sort)
            else if (e.text === "q") root.quit()
            else e.accepted = false
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // ── Processeur ──────────────────────────────────────────────────
            Panel {
                Layout.fillWidth: true
                implicitHeight: Math.max(220, Math.min(290, root.height * 0.27))
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 28
                    ColumnLayout {
                        Layout.fillHeight: true
                        Layout.preferredWidth: 150; Layout.fillWidth: false
                        spacing: 0
                        Caps { text: "CPU"; color: Theme.fg }
                        Big { value: root.s ? root.s.cpu : 0; size: 60; Layout.topMargin: 4 }
                        Caps {
                            text: root.s ? Math.round(root.s.temp) + "° · " + root.s.ghz.toFixed(1) + " GHz" : ""
                            color: root.s && root.s.temp >= 95 ? Theme.red : Theme.dim
                        }
                        Item { Layout.fillHeight: true }
                        Fact { label: "Load"; text: root.s ? root.s.load.map(l => l.toFixed(1)).join("  ") : "" }
                        Fact { label: "Fan"; text: root.s ? (root.s.fan ? root.s.fan + " rpm" : "off") : "" }
                        Fact { label: "Battery"; visible: UPower.displayDevice.isPresent; text: Math.round(UPower.displayDevice.percentage * 100) + "%" }
                        Fact { label: "Up"; text: root.s ? root.ago(root.s.up) : "" }
                    }
                    Item {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        Caps { text: root.s ? root.s.model : "" }
                        DotChart { anchors { fill: parent; topMargin: 24 } values: Stats.past.cpu; pitch: 9 }
                    }
                    // Chaque cœur : sa dernière minute en points, plus clair = plus occupé.
                    GridLayout {
                        Layout.fillHeight: true
                        Layout.preferredWidth: root.width * 0.42; Layout.fillWidth: false
                        flow: GridLayout.TopToBottom
                        rows: Math.ceil(cores.count / 2)
                        columnSpacing: 28; rowSpacing: 0
                        Repeater {
                            id: cores
                            model: root.s ? root.s.cores.length : 0
                            RowLayout {
                                id: core
                                required property int index
                                readonly property var c: root.s?.cores[index] ?? { name: "", load: 0, temp: 0 }
                                spacing: 10
                                Layout.fillWidth: true; Layout.fillHeight: true; Layout.maximumHeight: 40
                                Caps { text: core.c.name; Layout.preferredWidth: 26 }
                                DotChart { Layout.fillWidth: true; Layout.preferredHeight: 7; pitch: 9; values: Stats.past["core" + core.index] }
                                Mono { text: Math.round(core.c.load * 100) + "%"; color: core.c.load > 0.9 ? Theme.red : core.c.load > 0.05 ? Theme.fg : Theme.dim; Layout.preferredWidth: 38 }
                                Mono { visible: core.c.temp > 0; text: Math.round(core.c.temp) + "°"; color: core.c.temp >= 95 ? Theme.red : Theme.dim; Layout.preferredWidth: 30 }
                            }
                        }
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                columns: root.wide ? 2 : 1
                columnSpacing: 10; rowSpacing: 10

                // ── Carte graphique, mémoire, réseau, disques ───────────────
                GridLayout {
                    visible: root.roomy
                    columns: root.wide ? 1 : 4
                    columnSpacing: 10; rowSpacing: 10
                    Layout.fillWidth: !root.wide; Layout.fillHeight: root.wide
                    Layout.preferredWidth: root.wide ? Math.max(380, root.width * 0.23) : -1
                    Layout.preferredHeight: root.wide ? -1 : 200

                    Gauge {
                        title: "GPU"
                        note: root.card ? Math.round(root.card.temp) + "° · " + Math.round(root.card.watts) + " W" : root.s && root.s.gpu ? "asleep" : ""
                        hot: root.card && root.card.temp >= 87
                        value: Stats.past.gpu?.at(-1) ?? 0
                        values: Stats.past.gpu
                        facts: !root.s ? [] : [
                            root.card ? ["RTX", Math.round(root.card.use * 100) + "%  " + (root.card.used / 2**30).toFixed(1) + "/" + (root.card.total / 2**30).toFixed(0) + " GB"] : ["RTX", "–"],
                            ["Intel", Math.round(root.s.igpu * 100) + "%"]
                        ]
                    }
                    Gauge {
                        title: "Memory"
                        note: root.s ? Stats.size(root.s.mem[0]) + " / " + Stats.size(root.s.mem[1]) : ""
                        value: root.s ? root.s.mem[0] / root.s.mem[1] : 0
                        values: Stats.past.mem
                        facts: !root.s ? [] : [
                            ["Cache", Stats.size(root.s.cached)],
                            ["Swap", root.s.swap[1] ? Stats.size(root.s.swap[0]) + " / " + Stats.size(root.s.swap[1]) : "none"]
                        ]
                    }
                    Panel {
                        Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; Layout.preferredHeight: 1
                        ColumnLayout {
                            anchors { fill: parent; margins: 16 }
                            spacing: 6
                            RowLayout {
                                Caps { text: "Network"; color: Theme.fg; Layout.fillWidth: true }
                                Caps { text: root.s ? root.s.link[1] || "offline" : ""; visible: root.wide }
                            }
                            Stream { icon: "south"; value: root.s ? root.s.net[0] : 0; total: root.s ? root.s.moved[0] : 0; values: Stats.past.down }
                            Stream { icon: "north"; value: root.s ? root.s.net[1] : 0; total: root.s ? root.s.moved[1] : 0; values: Stats.past.up }
                        }
                    }
                    Panel {
                        Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; Layout.preferredHeight: 1
                        ColumnLayout {
                            anchors { fill: parent; margins: 16 }
                            spacing: 8
                            RowLayout {
                                Caps { text: "Disks"; color: Theme.fg; Layout.fillWidth: true }
                                Caps { text: "free" }
                            }
                            Repeater {
                                model: root.s ? root.s.mounts.slice(0, 3) : []
                                ColumnLayout {
                                    id: mount
                                    required property var modelData
                                    readonly property real full: modelData.used / modelData.total
                                    spacing: 6
                                    Layout.topMargin: 4
                                    RowLayout {
                                        Text { text: mount.modelData.name; textFormat: Text.PlainText; elide: Text.ElideRight; Layout.fillWidth: true; font.family: Theme.sans; font.pixelSize: 13; color: Theme.fg }
                                        Mono { text: Stats.size(mount.modelData.free) }
                                    }
                                    DotBar { Layout.fillWidth: true; size: 5; gap: 2; off: Theme.cardHi; value: mount.full; on: mount.full > 0.9 ? Theme.red : Theme.fg }
                                }
                            }
                            Item { Layout.fillHeight: true }
                            Fact { label: "Read"; text: root.s ? Stats.size(root.s.disk[0]) + "/s" : "" }
                            Fact { label: "Write"; text: root.s ? Stats.size(root.s.disk[1]) + "/s" : "" }
                        }
                    }
                }

                // ── Processus ───────────────────────────────────────────────
                Panel {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 0

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 4; Layout.rightMargin: 4; Layout.topMargin: 2
                            spacing: 8
                            Rectangle {
                                Layout.preferredWidth: 260; Layout.preferredHeight: 34
                                radius: 17
                                color: find.activeFocus ? Theme.cardHi : "transparent"
                                border { width: 1; color: find.activeFocus ? "transparent" : Theme.cardHi }
                                Icon { id: lens; x: 11; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 17; color: Theme.dim }
                                TextInput {
                                    id: find
                                    anchors { left: lens.right; leftMargin: 7; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                    clip: true
                                    font.family: Theme.sans; font.pixelSize: 14
                                    color: Theme.fg
                                    selectionColor: Theme.red
                                    cursorDelegate: Rectangle { width: 2; color: Theme.red; visible: find.activeFocus }
                                    onTextChanged: { root.first = 0; root.ask = null; root.again() }
                                    Text { visible: !find.text; text: "Find a process"; font: find.font; color: Theme.dim }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: e => { find.forceActiveFocus(); e.accepted = false } }
                            }
                            Item { Layout.fillWidth: true }
                            Caps { text: root.rows.length + (root.view === "apps" ? " apps" : " processes"); Layout.rightMargin: 8 }
                            Pill { text: "List"; on: root.view === "list"; onClicked: root.setView("list") }
                            Pill { text: "Tree"; on: root.view === "tree"; onClicked: root.setView("tree") }
                            Pill { text: "Apps"; on: root.view === "apps"; onClicked: root.setView("apps") }
                        }

                        Cells {
                            Layout.topMargin: 10; Layout.preferredHeight: 24
                            Head { key: "pid"; text: root.view === "apps" ? "Count" : "PID"; Layout.preferredWidth: 72 }
                            Head { key: "name"; text: "Name"; leading: true; Layout.preferredWidth: table.named; Layout.fillWidth: !table.commands }
                            Caps { visible: table.commands; text: "Command"; Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter }
                            Head { key: "user"; text: "User"; leading: true; Layout.preferredWidth: 96 }
                            Head { key: "threads"; text: "Threads"; Layout.preferredWidth: 72 }
                            Head { key: "mem"; text: "Memory"; Layout.preferredWidth: 84 }
                            Head { key: "gpu"; text: "GPU %"; Layout.preferredWidth: 62 }
                            Head { key: "cpu"; text: "CPU %"; Layout.preferredWidth: 62 }
                            Item { Layout.preferredWidth: 26 }
                        }
                        Item {
                            id: table
                            readonly property int lines: Math.max(1, Math.floor(height / 27))
                            readonly property bool commands: width > 900
                            readonly property int named: root.view === "tree" ? 300 : 210
                            Layout.fillWidth: true; Layout.fillHeight: true
                            onLinesChanged: root.scroll(0)
                            // Des lignes fixes sur lesquelles la liste défile, comme dans un terminal.
                            Column {
                                width: parent.width
                                Repeater {
                                    model: table.lines
                                    Rectangle {
                                        id: line
                                        required property int index
                                        readonly property var r: root.rows[root.first + index] ?? null
                                        readonly property bool chosen: r !== null && r.key === root.sel
                                        width: table.width; height: 27
                                        radius: 9
                                        visible: r !== null
                                        color: chosen ? Theme.fg : over.containsMouse || x_.containsMouse ? Theme.cardHi : "transparent"
                                        MouseArea {
                                            id: over
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                            onPositionChanged: root.hold()
                                            onPressed: { keys.forceActiveFocus(); root.hold(); root.ask = null; root.sel = line.r ? line.r.key : null }
                                        }
                                        Cells {
                                            anchors.fill: parent
                                            Mono { text: !line.r ? "" : root.view === "apps" ? (line.r.n > 1 ? "×" + line.r.n : "") : line.r.pid; color: line.chosen ? Theme.bg : Theme.dim; Layout.preferredWidth: 72 }
                                            Text {
                                                text: line.r ? line.r.name : ""
                                                textFormat: Text.PlainText; elide: Text.ElideRight
                                                leftPadding: line.r ? Math.min(line.r.depth, 12) * 14 : 0
                                                font.family: Theme.sans; font.pixelSize: 13
                                                color: line.chosen ? Theme.bg : line.r && line.r.state === "T" ? Theme.dim : Theme.fg
                                                Layout.preferredWidth: table.named; Layout.fillWidth: !table.commands
                                            }
                                            Text {
                                                visible: table.commands
                                                text: !line.r ? "" : line.r.state === "T" ? "paused" : line.r.state === "Z" ? "finished, waiting for its parent" : line.r.cmd
                                                textFormat: Text.PlainText; elide: Text.ElideRight
                                                font.family: Theme.mono; font.pixelSize: 11
                                                color: line.chosen ? Theme.faint : Theme.dim
                                                Layout.fillWidth: true; Layout.preferredWidth: 1
                                            }
                                            Text { text: line.r ? line.r.user : ""; elide: Text.ElideRight; font.family: Theme.sans; font.pixelSize: 12; color: line.chosen ? Theme.bg : Theme.dim; Layout.preferredWidth: 96 }
                                            Num { key: "threads"; text: line.r ? line.r.threads : ""; Layout.preferredWidth: 72; chosen: line.chosen }
                                            Num { key: "mem"; text: line.r && line.r.mem ? Stats.size(line.r.mem) : "–"; Layout.preferredWidth: 84; chosen: line.chosen }
                                            Num { key: "gpu"; text: line.r ? root.pct(line.r.gpu) : ""; Layout.preferredWidth: 62; chosen: line.chosen }
                                            Num { key: "cpu"; text: line.r ? root.pct(line.r.cpu) : ""; Layout.preferredWidth: 62; chosen: line.chosen }
                                            // La croix : arrêter ce processus.
                                            Icon {
                                                Layout.preferredWidth: 26; Layout.fillHeight: true
                                                opacity: line.chosen || over.containsMouse || x_.containsMouse ? 1 : 0
                                                text: "close"; size: 17
                                                color: x_.containsMouse ? Theme.red : line.chosen ? Theme.bg : Theme.dim
                                                MouseArea { id: x_; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onPositionChanged: root.hold(); onClicked: { keys.forceActiveFocus(); root.propose("TERM", line.r) } }
                                            }
                                        }
                                    }
                                }
                            }
                            MouseArea {
                                property real rest: 0
                                anchors.fill: parent
                                acceptedButtons: Qt.NoButton
                                onWheel: e => {
                                    root.hold()
                                    rest -= e.angleDelta.y / 40
                                    const n = Math.trunc(rest)
                                    rest -= n
                                    root.scroll(n)
                                }
                            }
                            Rectangle {
                                visible: root.rows.length > table.lines
                                anchors.right: parent.right; anchors.rightMargin: -5
                                width: 3; radius: 1.5
                                height: Math.max(24, parent.height * table.lines / Math.max(1, root.rows.length))
                                y: (parent.height - height) * root.first / Math.max(1, root.rows.length - table.lines)
                                color: Theme.faint
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: root.s !== null && !root.rows.length
                                text: "No process matches “" + find.text + "”"
                                textFormat: Text.PlainText
                                font.family: Theme.sans; font.pixelSize: 14; color: Theme.dim
                            }
                        }

                        // ── Le processus choisi, et de quoi l'arrêter ───────
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                            implicitHeight: 62
                            radius: 16
                            color: Theme.cardHi
                            RowLayout {
                                anchors { fill: parent; leftMargin: 18; rightMargin: 12 }
                                spacing: 8
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1
                                    spacing: 5
                                    Text {
                                        Layout.fillWidth: true
                                        textFormat: Text.PlainText; elide: Text.ElideRight
                                        font.family: Theme.sans; font.pixelSize: 14
                                        color: root.ask || root.cur || root.said ? Theme.fg : Theme.dim
                                        text: {
                                            if (root.ask) {
                                                const r = root.ask.row
                                                return ({ TERM: "Quit ", KILL: "Kill ", STOP: "Pause " })[root.ask.sig] + r.name + (r.all.length > 1 ? " (" + r.all.length + " processes)?" : "?")
                                            }
                                            return root.said || (root.cur ? root.cur.name : "Select a process to stop it")
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        textFormat: Text.PlainText; elide: Text.ElideRight
                                        font.family: Theme.mono; font.pixelSize: 11
                                        readonly property bool alarm: root.ask !== null && root.vital.includes(root.ask.row.name)
                                        color: alarm ? "#ff5a60" : Theme.dim
                                        text: {
                                            if (root.ask) return alarm ? "This can close your whole session"
                                                : ({ TERM: "It gets the chance to save first", KILL: "Unsaved work is lost", STOP: "It freezes until you resume it" })[root.ask.sig]
                                            const r = root.cur
                                            if (!r) return "↑↓ select   ←→ sort   / find   T quit   K kill   P pause   E tree   A apps"
                                            if (r.key === 2) return "The system itself"
                                            return (root.view === "apps" ? r.n + (r.n > 1 ? " processes" : " process") : "PID " + r.pid + " · from " + (Stats.procs.find(p => p.pid === r.ppid)?.name ?? "kernel"))
                                                + " · " + root.ago(Math.max(0, (root.s?.up ?? 0) - r.start / 100)) + (r.state === "T" ? " · paused" : "") + (r.cmd ? " · " + r.cmd : "")
                                        }
                                    }
                                }
                                Pill { visible: !!root.ask; text: "Cancel"; hint: "Esc"; onClicked: root.ask = null }
                                Pill { visible: !!root.ask; text: root.ask ? ({ TERM: "Quit", KILL: "Kill", STOP: "Pause" })[root.ask.sig] : ""; hint: "↵"; danger: root.ask?.sig === "KILL"; on: !danger; onClicked: root.confirm() }
                                Pill { visible: !root.ask && !!root.cur?.all.length; text: root.cur?.state === "T" ? "Resume" : "Pause"; hint: "P"; onClicked: root.pause(root.cur) }
                                Pill { visible: !root.ask && !!root.cur?.all.length; text: "Quit"; hint: "T"; onClicked: root.propose("TERM", root.cur) }
                                Pill { visible: !root.ask && !!root.cur?.all.length; text: "Kill"; hint: "K"; danger: true; onClicked: root.propose("KILL", root.cur) }
                            }
                        }
                    }
                }
            }
        }
    }

    component Panel: Rectangle { radius: 22; color: Theme.card }

    component Big: Row {
        id: big
        property real value
        property int size
        spacing: 4
        DotText { id: digits; text: Math.round(big.value * 100); font.pixelSize: big.size; color: big.value > 0.9 ? Theme.red : Theme.fg }
        Text { anchors.baseline: digits.baseline; text: "%"; font.family: Theme.mono; font.pixelSize: 15; color: Theme.dim }
    }

    component Fact: RowLayout {
        id: f
        property string label
        property string text
        Layout.fillWidth: true
        Layout.topMargin: 5
        Caps { text: f.label; Layout.fillWidth: true }
        Mono { text: f.text }
    }

    component Gauge: Panel {
        id: g
        property string title
        property string note
        property bool hot: false
        property real value
        property var values
        property var facts: []
        Layout.fillWidth: true; Layout.fillHeight: true
        Layout.preferredWidth: 1; Layout.preferredHeight: 1
        ColumnLayout {
            anchors { fill: parent; margins: 16 }
            spacing: 2
            RowLayout {
                Caps { text: g.title; color: Theme.fg; Layout.fillWidth: true }
                Caps { text: g.note; color: g.hot ? Theme.red : Theme.dim }
            }
            Big { value: g.value; size: 38 }
            DotChart { Layout.fillWidth: true; Layout.fillHeight: true; values: g.values }
            Item { implicitHeight: 3 }
            Repeater {
                model: g.facts
                Fact { required property var modelData; label: modelData[0]; text: modelData[1] }
            }
        }
    }

    // Un sens du réseau : le débit, sa courbe, et le total depuis le démarrage.
    component Stream: ColumnLayout {
        id: w
        property string icon
        property real value
        property real total
        property var values
        spacing: 4
        Layout.fillWidth: true; Layout.fillHeight: true
        RowLayout {
            spacing: 6
            Icon { text: w.icon; size: 15 }
            Text { text: Stats.size(w.value) + "/s"; font.family: Theme.mono; font.pixelSize: 13; color: Theme.fg; Layout.fillWidth: true }
            Mono { text: Stats.size(w.total); color: Theme.dim }
        }
        DotChart {
            Layout.fillWidth: true; Layout.fillHeight: true
            values: w.values; alarm: false
            max: Math.max(20000, ...(w.values || []).slice(-cols))
        }
    }

    component Cells: RowLayout {
        Layout.fillWidth: true
        spacing: 14
    }

    component Head: Item {
        id: h
        property string key
        property string text
        property bool leading: false
        implicitHeight: 24
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: h.leading ? 0 : h.width - width
            spacing: 3
            Icon { visible: root.sort === h.key; text: root.up ? "arrow_upward" : "arrow_downward"; size: 12; color: Theme.fg; anchors.verticalCenter: parent.verticalCenter }
            Caps { anchors.verticalCenter: parent.verticalCenter; text: h.text; color: root.sort === h.key || area.containsMouse ? Theme.fg : Theme.dim }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.sortBy(h.key) }
    }

    component Num: Mono {
        property string key
        property bool chosen
        color: chosen ? Theme.bg : root.sort === key ? Theme.fg : Theme.dim
    }

    component Pill: Rectangle {
        id: b
        property string text
        property string hint
        property bool on: false
        property bool danger: false
        signal clicked()
        implicitWidth: label.width + 28; implicitHeight: 34
        radius: 17
        color: danger ? (tap.containsMouse ? Qt.lighter(Theme.red, 1.15) : Theme.red) : on ? Theme.fg : tap.containsMouse ? Theme.faint : "transparent"
        border { width: danger || on ? 0 : 1; color: Theme.faint }
        Row {
            id: label
            anchors.centerIn: parent
            spacing: 8
            Text { id: t; text: b.text; font.family: Theme.sans; font.pixelSize: 13; color: b.on ? Theme.bg : Theme.fg }
            Text { visible: !!b.hint; anchors.baseline: t.baseline; text: b.hint; font.family: Theme.mono; font.pixelSize: 11; color: t.color; opacity: 0.6 }
        }
        MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { keys.forceActiveFocus(); b.clicked() } }
    }
}
