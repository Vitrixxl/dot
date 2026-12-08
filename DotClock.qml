pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import Quickshell

// L'heure, dessinée point par point. Quand un chiffre change, ses points
// glissent vers leur nouvelle place : ceux de trop se fondent dans un voisin,
// ceux qui manquent en sortent.
Item {
    id: root
    property real pitch: 17 // d'un point au suivant
    property real toPitch: pitch // où il va quand grow passe de 0 à 1
    property real grow: 0
    property color color: Theme.fg
    property string time: Qt.formatTime(clock.date, "HHmm")
    SystemClock { id: clock; precision: SystemClock.Minutes }

    // Calé sur les pixels de l'écran, pour un espacement identique partout.
    // Celui de la fenêtre : l'écran annonce 2 quand son échelle est de 1,25.
    readonly property real dpr: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    function size(pitch) {
        const raw = Math.max(2.5, pitch * dpr), px = raw < 3 ? raw : Math.round(raw) // tout petit, arrondir se voit
        const dot = Math.min(Math.ceil(px) - 1, Math.round(px * 0.84)) / dpr
        return { step: px / dpr, dot, round: px < 5 ? 0 : dot / 2 } // trop petit pour un cercle net
    }
    readonly property var from: size(pitch)
    readonly property var to: size(toPitch)
    readonly property real step: from.step + (to.step - from.step) * grow
    readonly property real dot: from.dot + (to.dot - from.dot) * grow
    readonly property real round: from.round + (to.round - from.round) * grow
    implicitWidth: 26 * step + dot
    implicitHeight: 6 * step + dot

    // 5 × 7 points par chiffre, 17 allumés au plus.
    readonly property var glyphs: [
        [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
        ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
        ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
        ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
        ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
        ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
        [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
        [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."]
    ]

    function cells(n) {
        const out = []
        glyphs[n].forEach((line, r) => { for (let c = 0; c < 5; c++) if (line[c] === "#") out.push({ c, r, on: true }) })
        return out
    }

    // Où va chaque point : les trajets les plus courts d'abord.
    function morph(from, n) {
        const to = cells(n)
        if (!from.length) from = Array.from({ length: 17 }, (_, i) => to[i] ?? { c: 2, r: 3, on: false })
        const far = (a, b) => Math.hypot(a.c - b.c, a.r - b.r)
        const pairs = []
        from.forEach((a, i) => to.forEach((b, j) => pairs.push([far(a, b) + (a.on ? 0 : 3), i, j])))
        pairs.sort((x, y) => x[0] - y[0])
        const next = [], taken = []
        for (const [, i, j] of pairs)
            if (!next[i] && !taken[j]) { next[i] = to[j]; taken[j] = true }
        return from.map((a, i) => next[i]
            ?? Object.assign({}, to.reduce((best, b) => far(a, b) < far(a, best) ? b : best), { on: false }))
    }

    Repeater {
        model: [0, 6, 16, 22] // colonne de gauche de chaque chiffre
        Item {
            id: digit
            required property int modelData
            required property int index
            readonly property int value: +root.time[index]
            property var slots: root.morph([], value)
            property bool ready: false
            x: modelData * root.step
            onValueChanged: if (ready) slots = root.morph(slots, value)
            Component.onCompleted: { slots = slots; ready = true }

            Repeater {
                model: 17
                Rectangle {
                    id: p
                    required property int index
                    readonly property var slot: digit.slots[index]
                    readonly property int wait: index * 14
                    component Glide: SequentialAnimation {
                        property alias target: move.target
                        property alias property: move.property
                        PauseAnimation { duration: p.wait }
                        NumberAnimation { id: move; duration: 720; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.6, 0, 0.1, 1, 1, 1] }
                    }
                    property real c: slot.c
                    property real r: slot.r
                    x: c * root.step
                    y: r * root.step
                    width: root.dot; height: width; radius: root.round
                    color: root.color
                    scale: slot.on ? 1 : 0
                    Behavior on c { enabled: digit.ready; Glide {} }
                    Behavior on r { enabled: digit.ready; Glide {} }
                    Behavior on scale { enabled: digit.ready; Glide {} }
                }
            }
        }
    }
    Repeater {
        model: [2, 4]
        Rectangle {
            required property int modelData
            x: 13 * root.step; y: modelData * root.step
            width: root.dot; height: width; radius: root.round
            color: root.color
        }
    }
}
