import QtQuick

// Une courbe en points : le présent à droite. Sur une seule ligne, c'est l'éclat du point qui compte.
Canvas {
    id: c
    property var values: []
    property int pitch: 7
    property real max: 1
    property bool alarm: true // rouge au-dessus de 90 %
    readonly property int cols: Math.max(1, Math.floor((width + 2) / pitch))
    readonly property int rows: Math.max(1, Math.floor((height + 2) / pitch))
    onValuesChanged: requestPaint()
    onColsChanged: requestPaint()
    onRowsChanged: requestPaint()
    onPaint: {
        const g = getContext("2d"), d = pitch - 2, step = (width - d) / Math.max(1, cols - 1), vs = values || []
        g.reset()
        for (let i = 0; i < cols; i++) {
            const raw = vs[vs.length - cols + i], v = raw === undefined ? -1 : raw / max
            const lit = v < 0 ? 0 : rows === 1 ? 1 : Math.max(1, Math.round(v * rows))
            for (let r = 0; r < rows; r++) {
                g.fillStyle = r >= lit ? Theme.cardHi : alarm && v > 0.9 ? Theme.red
                    : rows === 1 ? Qt.tint(Theme.cardHi, Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, Math.min(1, Math.sqrt(Math.max(0, v))))) : Theme.fg
                g.beginPath()
                g.ellipse(i * step, height - (r + 1) * pitch + 2, d, d)
                g.fill()
            }
        }
    }
}
