import QtQuick
import Quickshell
import Quickshell.Wayland

// Fond : noir à points, ou l'image de Theme.wallpaper.
PanelWindow {
    required property ShellScreen modelData
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.bg
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "dot-wallpaper"

    DotGrid { anchors.fill: parent; visible: !Theme.wallpaper }
    Image {
        anchors.fill: parent
        visible: !!Theme.wallpaper
        source: Theme.wallpaper ? "file://" + Theme.wallpaper : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
}
