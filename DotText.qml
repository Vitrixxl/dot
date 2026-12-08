import QtQuick

// Texte en points. Le rendu par défaut de Qt (champ de distance) soude les
// points voisins : on trace les vrais contours, avec les points ronds de Doto.
Text {
    font.family: Theme.dot
    font.variableAxes: ({ wght: 850, ROND: 100 })
    renderType: Text.CurveRendering
    color: Theme.fg
}
