import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Les prochains événements d'aujourd'hui et de demain, recopiés du téléphone (dot-drop).
ColumnLayout {
    id: root
    required property date now
    property var events: []
    readonly property var next: {
        const today = Qt.formatDate(now, "yyyy-MM-dd")
        const end = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 2)
        const until = Qt.formatDate(new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1), "yyyy-MM-dd")
        return events.filter(e => e.allDay ? e.last >= today && e.first <= until : e.end > now.getTime() && e.begin < end.getTime())
            .sort((a, b) => a.first.localeCompare(b.first) || b.allDay - a.allDay || a.begin - b.begin).slice(0, 4)
    }
    visible: next.length > 0
    spacing: 8

    FileView {
        path: Quickshell.env("HOME") + "/.local/share/dot-drop/agenda.json"
        printErrors: false
        onLoaded: {
            try { root.events = JSON.parse(text()) } catch (e) { console.warn("agenda", e) }
        }
    }

    Repeater {
        model: root.next
        RowLayout {
            id: row
            required property var modelData
            readonly property string today: Qt.formatDate(root.now, "yyyy-MM-dd")
            readonly property bool current: !modelData.allDay && modelData.begin <= root.now.getTime()
            Layout.fillWidth: true
            spacing: 12
            Caps {
                Layout.preferredWidth: 76
                // « WED 15:00 » quand ce n'est pas aujourd'hui.
                text: (row.modelData.first > row.today ? Qt.formatDate(new Date(row.modelData.first + "T12:00"), "ddd ") : "")
                    + (row.modelData.allDay ? "all day" : Qt.formatTime(new Date(row.modelData.begin), "HH:mm"))
                color: row.current ? Theme.red : Theme.dim
            }
            Rectangle { visible: !!row.modelData.color; implicitWidth: 7; implicitHeight: 7; radius: 3.5; color: row.modelData.color || Theme.fg }
            Text {
                Layout.fillWidth: true
                text: row.modelData.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Theme.sans; font.pixelSize: 13
                color: Theme.fg
            }
            Caps { visible: text !== ""; text: row.modelData.place.split(/[\n,]/)[0]; elide: Text.ElideRight; Layout.maximumWidth: 110; textFormat: Text.PlainText }
        }
    }
}
