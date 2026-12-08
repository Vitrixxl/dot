pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

// yay : tout mettre à jour d'un coup, chercher, installer, supprimer.
// Taper cherche partout ; vide, on voit les mises à jour.
Rectangle {
    id: root
    signal quit()
    property string view: "updates" // updates | installed
    property int sel: -1
    property bool details: false
    property var ask: null // { what, row, others } : en attente d'un mot de passe ou d'un oui
    property string said: ""

    readonly property string query: find.text.trim()
    readonly property bool finding: view === "updates" && query.length > 1
    readonly property var rows: {
        if (finding) return Yay.found
        const q = query.toLowerCase()
        const list = view === "installed" ? Yay.installed : Yay.updates
        return q ? list.filter(r => r.name.includes(q) || r.desc.toLowerCase().includes(q)) : list
    }
    readonly property bool busy: Yay.running
    readonly property bool failed: !busy && Yay.what !== "" && Yay.code !== 0 && Yay.code !== 101
    readonly property bool needPassword: ask !== null && !Yay.password && !ask.refused

    color: Theme.bg
    Component.onCompleted: { Yay.refresh(); find.forceActiveFocus() }
    onQueryChanged: { sel = -1; said = ""; Yay.search(view === "updates" ? query : "") }
    onViewChanged: { sel = -1; ask = null; Yay.search(view === "updates" ? query : ""); find.forceActiveFocus() }

    function propose(what, row) {
        if (busy) return
        said = ""
        ask = { what: what, row: row || null, others: null, refused: "" }
        if (what === "remove") Yay.removal(row.name)
        // Déjà dit le mot de passe : mettre à jour et installer partent tout de suite.
        if (Yay.password && what !== "remove") go()
        else if (!Yay.password) pass.forceActiveFocus()
    }
    function go() {
        if (!ask || ask.refused || (ask.what === "remove" && !ask.others)) return
        if (!Yay.password) {
            if (!pass.text) { pass.forceActiveFocus(); return }
            Yay.password = pass.text
        }
        pass.text = ""
        const r = ask.row
        last = ask
        Yay.run(ask.what, !r ? "" : ask.what === "install" ? r.repo + "/" + r.name : r.name)
        ask = null
        details = false
        find.forceActiveFocus()
    }
    property var last: null
    function back() {
        if (ask) { ask = null; pass.text = ""; find.forceActiveFocus() }
        else if (details) details = false
        else if (find.text) find.text = ""
        else if (Yay.what && !busy) Yay.dismiss()
        else quit()
    }
    function move(n) {
        sel = Math.max(0, Math.min(rows.length - 1, sel + n))
        table.positionViewAtIndex(sel, ListView.Contain)
    }
    function act(row) { if (row) { if (row.here) propose("remove", row); else if (row.repo) propose("install", row) } }
    function count(n, word) { return n + " " + word + (n === 1 ? "" : "s") }

    Connections {
        target: Yay
        function onCosted(name, others, refused) { if (root.ask && root.ask.what === "remove" && root.ask.row.name === name) root.ask = Object.assign({}, root.ask, { others: others, refused: refused }) }
        function onRunningChanged() {
            if (Yay.running) return
            if (Yay.code === 101 && root.last) { // mauvais mot de passe : on le redemande
                root.ask = root.last
                root.said = "Wrong password"
                Yay.dismiss()
                pass.forceActiveFocus()
            } else if (Yay.code !== 0) root.details = true
        }
    }

    Item {
        anchors.fill: parent
        Keys.onPressed: e => {
            e.accepted = true
            if (e.key === Qt.Key_Escape) root.back()
            else if (e.key === Qt.Key_Down) root.move(1)
            else if (e.key === Qt.Key_Up) root.move(-1)
            else if (e.key === Qt.Key_PageDown) root.move(10)
            else if (e.key === Qt.Key_PageUp) root.move(-10)
            else if (e.key === Qt.Key_Tab) root.view = root.view === "updates" ? "installed" : "updates"
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                if (root.ask) root.go()
                else if (root.sel >= 0) root.act(root.rows[root.sel])
                else if (root.finding) root.move(1)
                else if (root.view === "updates" && Yay.updates.length) root.propose("update")
            } else e.accepted = false
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // ── Combien, et tout mettre à jour ──────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 128
                radius: 22
                color: Theme.card
                RowLayout {
                    anchors { fill: parent; leftMargin: 22; rightMargin: 22 }
                    spacing: 18
                    DotText {
                        id: big
                        text: Yay.checking && isNaN(Yay.checked) ? "··" : Yay.updates.length
                        font.pixelSize: 76
                        color: Yay.updates.length ? Theme.fg : Theme.faint
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: Yay.checking && isNaN(Yay.checked) ? "Looking for updates" : !Yay.updates.length ? "Everything is up to date"
                                : Yay.updates.length === 1 ? "update is ready" : "updates are ready"
                            font.family: Theme.sans; font.pixelSize: 17; font.weight: Font.Medium
                            color: Theme.fg
                        }
                        Caps {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            color: Yay.error ? "#ff5a60" : Theme.dim
                            readonly property int aur: Yay.updates.filter(u => u.aur).length
                            text: Yay.error || (Yay.checking ? "Checking" : isNaN(Yay.checked) ? "" : (aur ? aur + " from the AUR · " : "") + "checked " + Qt.formatTime(Yay.checked, "HH:mm"))
                        }
                    }
                    IconButton { icon: "refresh"; size: 40; tint: Theme.dim; opacity: Yay.checking ? 0.4 : 1; onClicked: Yay.refresh() }
                    Pill { tall: true; on: true; visible: Yay.updates.length > 0 && !root.busy; text: "Update all"; onClicked: root.propose("update") }
                }
            }

            // ── La liste ────────────────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true; Layout.fillHeight: true
                radius: 22
                color: Theme.card
                clip: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 4; Layout.rightMargin: 4; Layout.topMargin: 2
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 38
                            radius: 19
                            color: find.activeFocus ? Theme.cardHi : "transparent"
                            border { width: 1; color: find.activeFocus ? "transparent" : Theme.cardHi }
                            Icon { id: lens; x: 13; anchors.verticalCenter: parent.verticalCenter; text: Yay.searching ? "hourglass_empty" : "search"; size: 18; color: Theme.dim }
                            TextInput {
                                id: find
                                anchors { left: lens.right; leftMargin: 9; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                clip: true
                                focus: true
                                font.family: Theme.sans; font.pixelSize: 14
                                color: Theme.fg
                                selectionColor: Theme.red
                                cursorDelegate: Rectangle { width: 2; color: Theme.red; visible: find.activeFocus }
                                Text { visible: !find.text; text: root.view === "installed" ? "Find an installed package" : "Search the repositories and the AUR"; font: find.font; color: Theme.dim }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: e => { find.forceActiveFocus(); e.accepted = false } }
                        }
                        Pill { text: "Updates"; on: root.view === "updates"; onClicked: { find.text = ""; root.view = "updates" } }
                        Pill { text: "Installed"; on: root.view === "installed"; onClicked: root.view = "installed" }
                    }

                    ListView {
                        id: table
                        visible: !root.details
                        Layout.fillWidth: true; Layout.fillHeight: true
                        clip: true
                        model: root.rows
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: Rectangle {
                            id: line
                            required property var modelData
                            required property int index
                            readonly property var r: modelData
                            readonly property bool chosen: index === root.sel
                            width: table.width; height: 48
                            radius: 14
                            color: chosen || over.containsMouse ? Theme.cardHi : "transparent"
                            MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: root.sel = line.index }
                            RowLayout {
                                anchors { fill: parent; leftMargin: 14; rightMargin: 8 }
                                spacing: 14
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1
                                    spacing: 2
                                    RowLayout {
                                        spacing: 8
                                        Text { Layout.maximumWidth: 360; text: line.r.name; elide: Text.ElideRight; font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.Medium; color: Theme.fg }
                                        Caps { visible: line.r.aur; text: "AUR"; font.pixelSize: 9 }
                                        Caps { visible: root.finding && line.r.here; text: "installed"; font.pixelSize: 9; color: Theme.fg }
                                    }
                                    Text { Layout.fillWidth: true; text: line.r.desc; textFormat: Text.PlainText; elide: Text.ElideRight; font.family: Theme.sans; font.pixelSize: 12; color: Theme.dim }
                                }
                                // L'ancienne version s'efface, la nouvelle ressort.
                                Row {
                                    visible: line.r.new !== undefined
                                    spacing: 8
                                    Mono { text: line.r.old ?? ""; color: Theme.dim; width: Math.min(implicitWidth, 150); elide: Text.ElideRight }
                                    Mono { text: "→"; color: Theme.dim }
                                    Mono { text: line.r.new ?? ""; width: Math.min(implicitWidth, 150); elide: Text.ElideRight }
                                }
                                Mono { visible: line.r.new === undefined; text: line.r.size ? Stats.size(line.r.size) : line.r.version ?? ""; color: Theme.dim; Layout.maximumWidth: 150; elide: Text.ElideRight }
                                IconButton {
                                    visible: root.finding && line.r.aur && !line.r.here
                                    icon: "code"; size: 32; tint: Theme.dim // ce que le paquet exécutera
                                    onClicked: Quickshell.execDetached(["xdg-open", "https://aur.archlinux.org/cgit/aur.git/tree/PKGBUILD?h=" + line.r.name])
                                }
                                Pill {
                                    visible: line.r.new === undefined && !root.busy
                                    opacity: line.chosen || over.containsMouse || hovered || !line.r.here ? 1 : 0
                                    text: line.r.here ? "Remove" : "Install"
                                    onClicked: { root.sel = line.index; root.act(line.r) }
                                }
                            }
                        }
                    }
                    Text {
                        parent: table
                        anchors.centerIn: parent
                        visible: !root.rows.length && !Yay.searching && !Yay.checking && (root.query !== "" || root.view === "updates")
                        text: root.query ? "Nothing matches “" + root.query + "”" : "Type to search for something to install"
                        textFormat: Text.PlainText
                        font.family: Theme.sans; font.pixelSize: 14; color: Theme.dim
                    }

                    // ── Ce que yay raconte ──────────────────────────────────
                    ListView {
                        id: tale
                        visible: root.details
                        Layout.fillWidth: true; Layout.fillHeight: true
                        Layout.margins: 8
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: Yay.log
                        property bool pinned: true // reste en bas, sauf si on est remonté lire
                        onMovementEnded: pinned = atYEnd
                        onCountChanged: if (pinned) Qt.callLater(positionViewAtEnd)
                        onVisibleChanged: if (visible) { pinned = true; Qt.callLater(positionViewAtEnd) }
                        delegate: Text {
                            required property string modelData
                            width: tale.width
                            text: modelData
                            textFormat: Text.PlainText
                            wrapMode: Text.WrapAnywhere
                            font.family: Theme.mono; font.pixelSize: 11
                            color: /^(error|==> ERROR|\s*-> error)/i.test(modelData) ? "#ff5a60" : /^(::|==>)/.test(modelData) ? Theme.fg : Theme.dim
                        }
                    }
                }
            }

            // ── En bas : la question, l'avancement, le résultat ─────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 70
                visible: root.ask !== null || Yay.what !== ""
                radius: 22
                color: Theme.cardHi
                RowLayout {
                    anchors { fill: parent; leftMargin: 20; rightMargin: 14 }
                    spacing: 10
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        spacing: 5
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.Medium
                            color: Theme.fg
                            text: {
                                const a = root.ask, name = a && a.row ? a.row.name : Yay.target.split("/").pop()
                                if (a) return a.what === "update" ? "Update " + root.count(Yay.updates.length, "package") : a.what === "install" ? "Install " + name : "Remove " + name
                                const w = Yay.what
                                if (root.busy) return w === "update" ? "Updating" : w === "install" ? "Installing " + name : "Removing " + name
                                if (Yay.code === 0) return w === "update" ? "Everything is up to date" : name + (w === "install" ? " is installed" : " is removed")
                                return Yay.code === 130 || Yay.code === -2 ? "Stopped" : "That didn't work"
                            }
                        }
                        DotBar {
                            visible: root.busy && Yay.steps > 0
                            Layout.fillWidth: true
                            value: Yay.steps ? Yay.step / Yay.steps : 0
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: text !== "" && !(root.busy && Yay.steps > 0)
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            font.family: Theme.mono; font.pixelSize: 11
                            color: root.said || root.failed || root.ask?.refused ? "#ff5a60" : Theme.dim
                            text: {
                                const a = root.ask
                                if (a) {
                                    if (a.refused) return a.refused
                                    if (root.said) return root.said
                                    if (a.what === "remove") return !a.others ? "…" : a.others.length ? "Also removes " + a.others.join(", ") : "Nothing else goes with it"
                                    return a.row && a.row.aur ? "From the AUR: written by users, checked by no one" : "Your password is asked once"
                                }
                                if (root.busy || root.failed) return Yay.log.slice().reverse().find(l => !root.failed || /error/i.test(l)) ?? Yay.log[Yay.log.length - 1] ?? "Starting"
                                return ""
                            }
                        }
                    }
                    Rectangle {
                        visible: root.needPassword
                        Layout.preferredWidth: 190; Layout.preferredHeight: 38
                        radius: 19
                        color: Theme.bg
                        border { width: 1; color: root.said ? Theme.red : Theme.faint }
                        TextInput {
                            id: pass
                            anchors { left: parent.left; right: parent.right; leftMargin: 16; rightMargin: 16; verticalCenter: parent.verticalCenter }
                            clip: true
                            echoMode: TextInput.Password
                            passwordCharacter: "●"
                            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                            font.family: Theme.sans; font.pixelSize: 13
                            color: Theme.fg
                            selectionColor: Theme.red
                            cursorDelegate: Rectangle { width: 2; color: Theme.red; visible: pass.activeFocus }
                            onTextEdited: root.said = ""
                            Text { visible: !pass.text; text: "Password"; font: pass.font; color: Theme.dim }
                        }
                    }
                    Pill { visible: root.ask !== null; text: "Cancel"; hint: "Esc"; onClicked: root.back() }
                    Pill {
                        visible: root.ask !== null && !root.ask.refused
                        text: root.ask ? ({ update: "Update", install: "Install", remove: "Remove" })[root.ask.what] : ""
                        hint: "↵"
                        danger: root.ask?.what === "remove"
                        on: !danger
                        onClicked: root.go()
                    }
                    Pill { visible: !root.ask && Yay.log.length > 0; text: root.details ? "Hide details" : "Details"; onClicked: root.details = !root.details }
                    Pill { visible: !root.ask && root.busy; text: "Stop"; onClicked: Yay.stop() }
                    Pill { visible: !root.ask && !root.busy; text: "Done"; on: true; onClicked: { root.details = false; Yay.dismiss(); find.forceActiveFocus() } }
                }
            }
        }
    }

    component Pill: Rectangle {
        id: b
        property string text
        property string hint
        property bool on: false
        property bool danger: false
        property bool tall: false
        readonly property bool hovered: tap.containsMouse
        signal clicked()
        implicitWidth: label.width + (tall ? 44 : 28); implicitHeight: tall ? 48 : 34
        radius: height / 2
        color: danger ? (hovered ? Qt.lighter(Theme.red, 1.15) : Theme.red) : on ? Theme.fg : hovered ? Theme.faint : "transparent"
        border { width: danger || on ? 0 : 1; color: Theme.faint }
        Row {
            id: label
            anchors.centerIn: parent
            spacing: 8
            Text { id: t; text: b.text; font.family: Theme.sans; font.pixelSize: b.tall ? 15 : 13; font.weight: b.tall ? Font.Medium : Font.Normal; color: b.on ? Theme.bg : Theme.fg }
            Text { visible: !!b.hint; anchors.baseline: t.baseline; text: b.hint; font.family: Theme.mono; font.pixelSize: 11; color: t.color; opacity: 0.6 }
        }
        MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }
}
