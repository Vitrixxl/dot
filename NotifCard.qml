pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications

// Une notification : icône, app, titre, texte, actions.
RowLayout {
    id: c
    property Notification n
    property int lines: 3
    spacing: 12

    readonly property string icon: {
        if (!n) return ""
        const i = n.appIcon
        if (i.startsWith("/") || i.startsWith("file:")) return i
        const e = n.desktopEntry ? DesktopEntries.byId(n.desktopEntry) : null
        return Ui.icon(i) || Ui.icon(e ? e.icon : "")
    }

    ClippingRectangle {
        Layout.preferredWidth: 38
        Layout.preferredHeight: 38
        Layout.alignment: Qt.AlignTop
        radius: 12
        color: Theme.card
        Image {
            id: img
            anchors.fill: parent
            visible: status === Image.Ready
            source: c.n && c.n.image ? c.n.image : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Icon {
            visible: !img.visible && !c.icon
            anchors.centerIn: parent
            text: "notifications"; size: 20
        }
        IconImage {
            visible: !img.visible && c.icon !== ""
            anchors.centerIn: parent
            implicitSize: 22
            source: c.icon
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Caps { text: c.n ? c.n.appName : "" }
            Rectangle {
                visible: c.n && c.n.urgency === NotificationUrgency.Critical
                width: 5; height: 5; radius: 2.5; color: Theme.red
            }
            Item { Layout.fillWidth: true }
            Icon {
                text: "close"; size: 14; color: closeArea.containsMouse ? Theme.fg : Theme.faint
                MouseArea {
                    id: closeArea
                    anchors.fill: parent; anchors.margins: -6
                    hoverEnabled: true
                    onClicked: {
                        if (Ui.popup === c.n) Ui.popup = null
                        c.n.dismiss()
                    }
                }
            }
        }
        Text {
            Layout.fillWidth: true
            text: c.n ? c.n.summary : ""
            elide: Text.ElideRight
            font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.Medium
            color: Theme.fg
        }
        Text {
            Layout.fillWidth: true
            visible: text !== ""
            text: c.n ? c.n.body : ""
            textFormat: Text.StyledText
            wrapMode: Text.Wrap
            maximumLineCount: c.lines
            elide: Text.ElideRight
            font.family: Theme.sans; font.pixelSize: 12
            color: Theme.dim
            linkColor: Theme.fg
            onLinkActivated: link => Qt.openUrlExternally(link)
        }
        Flow {
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 6
            visible: actions.count > 0
            Repeater {
                id: actions
                model: c.n ? c.n.actions.filter(a => a.identifier !== "default") : []
                Rectangle {
                    required property NotificationAction modelData
                    width: label.implicitWidth + 24; height: 26; radius: 13
                    color: act.containsMouse ? Theme.fg : Theme.card
                    Caps {
                        id: label
                        anchors.centerIn: parent
                        text: parent.modelData.text
                        color: act.containsMouse ? Theme.bg : Theme.fg
                    }
                    MouseArea {
                        id: act
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            parent.modelData.invoke()
                            if (Ui.popup === c.n) Ui.popup = null
                        }
                    }
                }
            }
        }
    }
}
