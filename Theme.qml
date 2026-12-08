pragma Singleton
import QtQuick
import Quickshell

// Monochrome, une seule couleur d'accent, et le point comme motif.
Singleton {
    readonly property color bg: "#000000"
    readonly property color surface: "#0d0d0e"
    readonly property color card: "#1a1a1c"
    readonly property color cardHi: "#262629"
    readonly property color line: "#232326"
    readonly property color fg: "#f2f2f2"
    readonly property color dim: "#8c8c90"
    readonly property color faint: "#47474b"
    readonly property color red: "#d71921"

    readonly property string dot: "Doto"
    readonly property string mono: "Geist Mono"
    readonly property string sans: "Geist"
    readonly property string icons: "Material Symbols Rounded"

    // Courbe « emphasized » : départ vif, arrivée longue et douce.
    readonly property var emph: [0.05, 0.7, 0.1, 1, 1, 1]
    // Pour ce qui voyage : on doit voir le trajet.
    readonly property var glide: [0.3, 0, 0.05, 1, 1, 1]
    readonly property int fast: 160
    readonly property int med: 300
    readonly property int slow: 460

    // 37 pixels à l'échelle 1,25, impair comme l'heure, les espaces et le point rouge : ils se centrent pile.
    readonly property real islandTop: 6.4
    readonly property real islandH: 29.6
    // Hauteur réservée en haut de chaque écran pour l'îlot au repos.
    readonly property int reserve: 40

    // Fond d'écran : vide = noir à points. Sinon un chemin d'image.
    readonly property string wallpaper: ""
}
