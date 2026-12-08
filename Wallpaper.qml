import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

// Fond : noir à points qui s'éclairent autour du curseur, ou l'image de Theme.wallpaper.
PanelWindow {
    id: wall
    required property ShellScreen modelData
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.bg
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "dot-wallpaper"

    readonly property int step: 24
    readonly property real dot: 2.8
    readonly property real reach: 180 // portée de la lumière

    // Un cache noir percé de trous, dessiné une fois ; derrière, la couleur des points et le halo.
    Rectangle {
        anchors.fill: parent
        visible: !Theme.wallpaper
        color: "#424246"
        clip: true

        HoverHandler {
            id: mouse
            // Le curseur parti, le halo s'éteint sur place.
            onPointChanged: if (hovered) {
                light.x = point.position.x - wall.reach
                light.y = point.position.y - wall.reach
            }
        }

        Shape {
            id: light
            width: wall.reach * 2
            height: width
            opacity: mouse.hovered ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.med; easing.type: Easing.OutQuad } }
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: wall.reach; centerY: wall.reach
                    focalX: wall.reach; focalY: wall.reach
                    centerRadius: wall.reach
                    GradientStop { position: 0; color: "#fff2f2f2" }
                    GradientStop { position: 0.35; color: "#8cf2f2f2" }
                    GradientStop { position: 0.7; color: "#26f2f2f2" }
                    GradientStop { position: 1; color: "#00f2f2f2" }
                }
                PathRectangle { width: light.width; height: light.height }
            }
        }

        Canvas {
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                ctx.fillStyle = Theme.bg
                ctx.fillRect(0, 0, width, height)
                ctx.globalCompositeOperation = "destination-out"
                const ox = Math.floor((width % wall.step) / 2), oy = Math.floor((height % wall.step) / 2)
                for (let x = ox; x <= width; x += wall.step)
                    for (let y = oy; y <= height; y += wall.step) {
                        ctx.beginPath()
                        ctx.arc(x, y, wall.dot, 0, 2 * Math.PI)
                        ctx.fill()
                    }
            }
        }
    }
    Image {
        anchors.fill: parent
        visible: !!Theme.wallpaper
        source: Theme.wallpaper ? "file://" + Theme.wallpaper : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
}
