import QtQuick
import Quickshell.Services.Mpris

Row {
    property MprisPlayer player
    spacing: 2
    IconButton { icon: "skip_previous"; onClicked: parent.player.previous() }
    IconButton {
        icon: parent.player && parent.player.isPlaying ? "pause" : "play_arrow"
        active: true
        onClicked: parent.player.togglePlaying()
    }
    IconButton { icon: "skip_next"; onClicked: parent.player.next() }
}
