pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets

// Lanceur : les applis souvent ouvertes d'abord, icônes en noir et blanc.
FocusScope {
    id: root
    focus: true
    implicitWidth: 560
    implicitHeight: 60 + (results.length ? list.contentHeight + 14 : 0)

    property string query: ""
    property int sel: 0
    onQueryChanged: sel = 0

    readonly property var apps: DesktopEntries.applications.values.filter(e => !e.noDisplay)
    readonly property var results: {
        const q = query.trim().toLowerCase()
        const L = Ui.launches
        const uses = a => L[a.id] || 0
        if (!q) {
            const used = apps.filter(a => uses(a) > 0).sort((a, b) => uses(b) - uses(a))
            return (used.length ? used : apps.slice().sort((a, b) => a.name.localeCompare(b.name))).slice(0, 6)
        }
        return apps.map(a => [a, score(a, q)])
            .filter(x => x[1] > 0)
            .sort((x, y) => y[1] - x[1] || uses(y[0]) - uses(x[0]))
            .slice(0, 7)
            .map(x => x[0])
    }

    function score(a, q) {
        const name = a.name.toLowerCase()
        if (name.startsWith(q)) return 100
        if (name.split(/[\s\-_.]/).some(w => w.startsWith(q))) return 80
        if (name.includes(q)) return 60
        const extra = [a.genericName, a.id, ...(a.keywords || [])].join(" ").toLowerCase()
        if (extra.includes(q)) return 30
        let i = 0
        for (const ch of name) if (ch === q[i]) i++
        return i === q.length ? 10 : 0
    }

    function launch(a) {
        if (!a) return
        const L = Object.assign({}, Ui.launches)
        L[a.id] = (L[a.id] || 0) + 1
        Ui.launches = L
        if (a.runInTerminal) Ui.run(["xdg-terminal-exec", ...a.command])
        else a.execute()
        Ui.close()
    }

    function move(d) { if (results.length) sel = (sel + d + results.length) % results.length }

    Row {
        id: search
        x: 22; y: 0
        height: 60
        spacing: 12
        Icon { text: "search"; size: 20; color: Theme.dim; anchors.verticalCenter: parent.verticalCenter }
        TextInput {
            id: input
            anchors.verticalCenter: parent.verticalCenter
            width: root.width - 90
            focus: true
            font.family: Theme.sans; font.pixelSize: 17
            color: Theme.fg
            selectionColor: Theme.red
            cursorDelegate: Rectangle { width: 2; color: Theme.red }
            onTextChanged: root.query = text
            Caps {
                visible: !input.text
                anchors.verticalCenter: parent.verticalCenter
                text: "Search apps"
                font.pixelSize: 12
                color: Theme.faint
            }
            Keys.onPressed: e => {
                const ctrl = e.modifiers & Qt.ControlModifier
                if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab || (ctrl && e.key === Qt.Key_N)) { root.move(1); e.accepted = true }
                else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab || (ctrl && e.key === Qt.Key_P)) { root.move(-1); e.accepted = true }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.launch(root.results[root.sel]); e.accepted = true }
            }
        }
    }

    ListView {
        id: list
        anchors { top: search.bottom; left: parent.left; right: parent.right; margins: 8; topMargin: 0 }
        height: contentHeight
        interactive: false
        spacing: 2
        model: root.results
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool current: index === root.sel
            width: list.width
            height: 50
            radius: 18
            color: current ? Theme.card : "transparent"
            Behavior on color { ColorAnimation { duration: Theme.fast } }

            IconImage {
                id: ic
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 28
                source: Ui.icon(row.modelData.icon)
                visible: source != ""
                layer.enabled: true
                layer.effect: MultiEffect {
                    saturation: row.current ? 0 : -1
                    brightness: row.current ? 0 : -0.1
                    Behavior on saturation { NumberAnimation { duration: Theme.med } }
                }
            }
            DotText {
                visible: !ic.visible
                anchors.centerIn: ic
                text: row.modelData.name.charAt(0).toUpperCase()
                font.pixelSize: 26
                color: row.current ? Theme.red : Theme.dim
            }
            Column {
                anchors { left: ic.right; leftMargin: 14; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                spacing: 1
                Text {
                    width: parent.width
                    text: row.modelData.name
                    elide: Text.ElideRight
                    font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.Medium
                    color: row.current ? Theme.fg : "#cfcfd2"
                }
                Caps {
                    width: parent.width
                    visible: text !== ""
                    text: row.modelData.genericName || row.modelData.comment
                    elide: Text.ElideRight
                    font.pixelSize: 9
                    color: Theme.faint
                }
            }
            Rectangle {
                visible: row.current
                width: 6; height: 6; radius: 3
                color: Theme.red
                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: root.sel = row.index
                onClicked: root.launch(row.modelData)
            }
        }
    }
}
