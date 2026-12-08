//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io

// Dot : shell monochrome pour Hyprland. Tout passe par `qs ipc call …`.
ShellRoot {
    Variants { model: Quickshell.screens; Wallpaper {} }
    Variants { model: Quickshell.screens; Island {} }
    Lock {}
    Overview { id: overview }
    Screenshot { id: shot }
    LazyLoader {
        active: Ui.monitorWindow
        FloatingWindow {
            title: "Monitor"
            implicitWidth: 1280; implicitHeight: 900
            minimumSize: Qt.size(820, 560)
            color: Theme.bg
            onClosed: Ui.monitorWindow = false
            Monitor { anchors.fill: parent; onQuit: Ui.monitorWindow = false }
        }
    }
    LazyLoader {
        active: Ui.packagesWindow
        FloatingWindow {
            title: "Packages"
            implicitWidth: 900; implicitHeight: 760
            minimumSize: Qt.size(560, 420)
            color: Theme.bg
            onClosed: Ui.packagesWindow = false
            Packages { anchors.fill: parent; onQuit: Ui.packagesWindow = false }
        }
    }

    IpcHandler {
        target: "island"
        function launcher(): void { Ui.toggle("launcher") }
        function control(): void { Ui.toggle("control") }
        function wifi(): void { Ui.toggle("control", "wifi") }
        function share(): void { Ui.toggle("control", "share") }
        function bluetooth(): void { Ui.toggle("control", "bluetooth") }
        function sound(): void { Ui.toggle("control", "sound") }
        function power(): void { Ui.toggle("power") }
        function clipboard(): void { Ui.toggle("clipboard") }
        function monitor(): void { Ui.monitor() }
        function packages(): void { Ui.packages() }
        function phone(on: bool): void { Ui.phone = on }
        function close(): void { Ui.close() }
    }
    IpcHandler {
        target: "lock"
        function lock(): void { Ui.locked = true }
    }
    IpcHandler {
        target: "overview"
        function toggle(): void { overview.toggle() }
        function open(): void { overview.show() }
        function close(): void { if (overview.open) overview.hide() }
    }
    IpcHandler {
        target: "shot"
        // mode : region | screen | window | record
        function take(mode: string, save: bool): void { shot.take(mode, save) }
    }
    IpcHandler {
        target: "brightness"
        function up(): void { Ui.stepBrightness(0.05) }
        function down(): void { Ui.stepBrightness(-0.05) }
    }
    IpcHandler {
        target: "notifications"
        function dnd(): void { Ui.dnd = !Ui.dnd }
        function clear(): void { Ui.clearNotifications() }
    }
}
