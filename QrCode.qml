import QtQuick
import "qrcode.js" as Lib

// Un QR code en points, sur blanc pour que tout téléphone le lise.
Rectangle {
    id: qr
    property string text
    property int cell: 7
    readonly property var dots: {
        if (!text) return []
        Lib.qrcode.stringToBytes = Lib.qrcode.stringToBytesFuncs["UTF-8"]
        const q = Lib.qrcode(0, "M"), out = []
        q.addData(text)
        q.make()
        const n = q.getModuleCount()
        for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) if (q.isDark(y, x))
            out.push({ x, y, eye: (x < 7 || x >= n - 7) && y < 7 || x < 7 && y >= n - 7 })
        return out
    }
    // Le dernier point allumé est dans le coin d'un repère : il donne la taille.
    readonly property int count: dots.reduce((m, d) => Math.max(m, d.x + 1), 0)
    implicitWidth: (count + 8) * cell
    implicitHeight: implicitWidth
    radius: 28
    color: "#ffffff"
    Repeater {
        model: qr.dots
        Rectangle {
            required property var modelData
            x: (modelData.x + 4) * qr.cell
            y: (modelData.y + 4) * qr.cell
            width: qr.cell; height: qr.cell
            radius: modelData.eye ? 0 : qr.cell / 2
            antialiasing: !modelData.eye
            color: "#000000"
        }
    }
}
