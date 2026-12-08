pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Historique du presse-papiers (cliphist) : taper filtre, Entrée recopie, Suppr efface.
FocusScope {
    id: root
    focus: true
    implicitWidth: 560
    implicitHeight: 60 + (results.length ? Math.min(list.contentHeight, 420) + 14 : 40)

    property var entries: []
    property int sel: 0
    readonly property var results: {
        const q = input.text.toLowerCase()
        return q ? entries.filter(e => e.text.toLowerCase().includes(q)) : entries
    }
    onResultsChanged: sel = 0

    Process {
        id: lister
        running: true
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.entries = text.split("\n").filter(l => l).slice(0, 200).map(l => {
                const tab = l.indexOf("\t")
                const body = l.slice(tab + 1)
                const img = body.match(/^\[\[ binary data (.*) \]\]$/)
                return { line: l, id: l.slice(0, tab), text: img ? img[1] : body, image: !!img }
            })
        }
    }

    function pick(e) {
        if (!e) return
        Ui.sh(`cliphist decode ${e.id} | wl-copy`)
        Ui.close()
    }
    function remove(e) {
        if (!e) return
        Ui.sh(`printf '%s' '${e.id}\t' | cliphist delete`)
        entries = entries.filter(x => x !== e)
    }

    Row {
        id: search
        x: 22
        height: 60
        spacing: 12
        Icon { text: "content_paste"; size: 20; color: Theme.dim; anchors.verticalCenter: parent.verticalCenter }
        TextInput {
            id: input
            anchors.verticalCenter: parent.verticalCenter
            width: root.width - 90
            focus: true
            font.family: Theme.sans; font.pixelSize: 17
            color: Theme.fg
            selectionColor: Theme.red
            cursorDelegate: Rectangle { width: 2; color: Theme.red }
            Caps {
                visible: !input.text
                anchors.verticalCenter: parent.verticalCenter
                text: "Search clipboard"
                font.pixelSize: 12
                color: Theme.faint
            }
            Keys.onPressed: e => {
                const n = root.results.length
                const ctrl = e.modifiers & Qt.ControlModifier
                if (!n) return
                if (e.key === Qt.Key_Down || (ctrl && e.key === Qt.Key_N)) { root.sel = (root.sel + 1) % n; e.accepted = true }
                else if (e.key === Qt.Key_Up || (ctrl && e.key === Qt.Key_P)) { root.sel = (root.sel + n - 1) % n; e.accepted = true }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.pick(root.results[root.sel]); e.accepted = true }
                else if (e.key === Qt.Key_Delete) { root.remove(root.results[root.sel]); e.accepted = true }
                list.positionViewAtIndex(root.sel, ListView.Contain)
            }
        }
    }

    Caps {
        visible: !root.results.length
        anchors { top: search.bottom; horizontalCenter: parent.horizontalCenter }
        text: lister.running ? "" : "Nothing copied yet"
        color: Theme.faint
    }

    ListView {
        id: list
        anchors { top: search.bottom; left: parent.left; right: parent.right; margins: 8; topMargin: 0 }
        height: Math.min(contentHeight, 420)
        clip: true
        spacing: 2
        model: root.results
        highlightMoveDuration: Theme.fast
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool current: index === root.sel
            width: list.width
            height: 42
            radius: 16
            color: current ? Theme.card : "transparent"
            Behavior on color { ColorAnimation { duration: Theme.fast } }
            Icon {
                id: kind
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.image ? "image" : "notes"
                size: 16
                color: row.current ? Theme.fg : Theme.faint
            }
            Text {
                anchors { left: kind.right; leftMargin: 12; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                text: row.modelData.text.replace(/\s+/g, " ")
                elide: Text.ElideRight
                font.family: row.modelData.image ? Theme.mono : Theme.sans
                font.pixelSize: 13
                color: row.current ? Theme.fg : Theme.dim
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: root.sel = row.index
                onClicked: root.pick(row.modelData)
            }
        }
    }
}
