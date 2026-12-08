import QtQuick

// Grille de points discrète, dessinée une fois.
Canvas {
    id: grid
    property int step: 26
    property real dot: 1.3
    property color tint: "#1c1c1e"
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = tint
        const ox = (width % step) / 2, oy = (height % step) / 2
        for (let x = ox; x <= width; x += step)
            for (let y = oy; y <= height; y += step) {
                ctx.beginPath()
                ctx.arc(x, y, dot, 0, 2 * Math.PI)
                ctx.fill()
            }
    }
}
