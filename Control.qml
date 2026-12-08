pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.Notifications

// Centre de contrôle : réglages rapides, puis une page par sujet.
Item {
    id: root
    property string screenName
    implicitWidth: 420
    implicitHeight: (current ? current.implicitHeight : 200) + 36

    readonly property Item current: [mainPage, wifiPage, sharePage, btPage, soundPage].find(p => p.on)?.item ?? null

    readonly property WifiDevice wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wifiNet: wifi ? wifi.networks.values.find(n => n.connected) ?? null : null
    property string sharing: wifiNet ? wifiNet.name : "" // le réseau à montrer au téléphone
    readonly property BluetoothAdapter bt: Bluetooth.defaultAdapter
    readonly property var btConnected: Bluetooth.devices.values.filter(d => d.connected)
    readonly property MprisPlayer player: {
        const ps = Mpris.players.values
        return ps.find(p => p.isPlaying) || ps[0] || null
    }

    component SubPage: Loader {
        required property string name
        readonly property bool on: Ui.page === name
        active: on || opacity > 0
        opacity: on ? 1 : 0
        x: 18 + (on ? 0 : name === "main" ? -24 : 24)
        y: 18
        width: root.width - 36
        Behavior on opacity { NumberAnimation { duration: Theme.med; easing.type: Easing.InOutQuad } }
        Behavior on x { NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emph } }
    }

    SubPage { id: mainPage; name: "main"; sourceComponent: MainPage {} }
    SubPage { id: wifiPage; name: "wifi"; sourceComponent: WifiPage {} }
    SubPage { id: sharePage; name: "share"; sourceComponent: SharePage {} }
    SubPage { id: btPage; name: "bluetooth"; sourceComponent: BtPage {} }
    SubPage { id: soundPage; name: "sound"; sourceComponent: SoundPage {} }

    // ── Accueil ─────────────────────────────────────────────────────────────
    component MainPage: ColumnLayout {
        spacing: 12

        // En haut, la place des points de la barre ; dessous, celle de l'heure. C'est Island qui les y amène.
        Item { Layout.preferredHeight: 14 }
        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 4
            spacing: 10
            Column {
                spacing: 12
                SystemClock { id: clock; precision: SystemClock.Minutes }
                Item { width: 130; height: 33 }
                Caps { text: Qt.formatDate(clock.date, "dddd dd MMMM") }
            }
            Item { Layout.fillWidth: true }
            Column {
                readonly property var bat: UPower.displayDevice
                visible: bat && bat.isLaptopBattery
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: 2
                spacing: 6
                Caps {
                    anchors.right: parent.right
                    text: (UPower.onBattery ? "" : "charging · ") + (parent.bat ? Math.round(parent.bat.percentage * 100) : 0) + "%"
                    color: parent.bat && parent.bat.percentage < 0.2 && UPower.onBattery ? Theme.red : Theme.fg
                }
                DotBar {
                    width: 94
                    value: parent.bat ? parent.bat.percentage : 0
                    on: parent.bat && parent.bat.percentage < 0.2 && UPower.onBattery ? Theme.red : Theme.fg
                }
            }
            IconButton {
                Layout.alignment: Qt.AlignBottom
                icon: "package_2"; size: 36
                onClicked: Ui.packages()
            }
            IconButton {
                Layout.alignment: Qt.AlignBottom
                icon: "monitoring"; size: 36
                onClicked: Ui.monitor()
            }
            IconButton {
                Layout.alignment: Qt.AlignBottom
                icon: "power_settings_new"; size: 36
                onClicked: Ui.open("power")
            }
        }

        Agenda { now: clock.date; Layout.fillWidth: true; Layout.bottomMargin: 4 }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8; columnSpacing: 8
            Tile {
                icon: root.wifi && Networking.wifiEnabled ? "wifi" : "wifi_off"
                label: "Wi-Fi"
                sub: !Networking.wifiEnabled ? "Off" : root.wifiNet ? root.wifiNet.name : "Not connected"
                on: Networking.wifiEnabled
                more: true
                onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                onOpened: Ui.page = "wifi"
            }
            Tile {
                icon: root.bt && root.bt.enabled ? "bluetooth" : "bluetooth_disabled"
                label: "Bluetooth"
                sub: !root.bt ? "Unavailable" : !root.bt.enabled ? "Off"
                    : root.btConnected.length ? root.btConnected[0].name : "On"
                on: root.bt && root.bt.enabled
                more: true
                onToggled: if (root.bt) root.bt.enabled = !root.bt.enabled
                onOpened: Ui.page = "bluetooth"
            }
            Tile {
                icon: Ui.dnd ? "do_not_disturb_on" : "notifications"
                label: "Do not disturb"
                sub: Ui.dnd ? "On" : "Off"
                on: Ui.dnd
                onToggled: Ui.dnd = !Ui.dnd
            }
            Tile {
                icon: "nightlight"
                label: "Night light"
                sub: Ui.nightLight ? "4200 K" : "Off"
                on: Ui.nightLight
                onToggled: Ui.nightLight = !Ui.nightLight
            }
            Tile {
                readonly property var order: PowerProfiles.hasPerformanceProfile
                    ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
                    : [PowerProfile.PowerSaver, PowerProfile.Balanced]
                icon: PowerProfiles.profile === PowerProfile.PowerSaver ? "eco"
                    : PowerProfiles.profile === PowerProfile.Performance ? "speed" : "balance"
                label: "Power mode"
                sub: PowerProfile.toString(PowerProfiles.profile).replace(/([a-z])([A-Z])/g, "$1 $2")
                on: PowerProfiles.profile !== PowerProfile.Balanced
                onToggled: PowerProfiles.profile = order[(order.indexOf(PowerProfiles.profile) + 1) % order.length]
            }
            Tile {
                readonly property bool muted: Ui.source && Ui.source.audio && Ui.source.audio.muted
                icon: muted ? "mic_off" : "mic"
                label: "Microphone"
                sub: muted ? "Muted" : "Live"
                on: !muted
                more: true
                onToggled: if (Ui.source) Ui.source.audio.muted = !muted
                onOpened: Ui.page = "sound"
            }
        }

        Slider {
            Layout.fillWidth: true
            icon: "light_mode"
            value: Ui.brightness
            onMoved: v => Ui.setBrightness(v)
        }
        Slider {
            Layout.fillWidth: true
            readonly property bool muted: Ui.sink && Ui.sink.audio && Ui.sink.audio.muted
            icon: muted ? "volume_off" : "volume_up"
            value: Ui.sink && Ui.sink.audio && !muted ? Ui.sink.audio.volume : 0
            onMoved: v => { Ui.sink.audio.muted = false; Ui.sink.audio.volume = v }
            onIconClicked: Ui.sink.audio.muted = !muted
            onMore: Ui.page = "sound"
            hasMore: true
        }

        // Lecture en cours
        Rectangle {
            Layout.fillWidth: true
            visible: root.player !== null
            implicitHeight: 72
            radius: 22
            color: Theme.card
            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12
                ClippingRectangle {
                    Layout.preferredWidth: 48; Layout.preferredHeight: 48
                    radius: 14
                    color: Theme.cardHi
                    Image {
                        anchors.fill: parent
                        source: root.player ? root.player.trackArtUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: root.player ? root.player.trackTitle || root.player.identity : ""
                        elide: Text.ElideRight
                        font.family: Theme.sans; font.pixelSize: 13; font.weight: Font.Medium
                        color: Theme.fg
                    }
                    Caps {
                        Layout.fillWidth: true
                        text: root.player ? root.player.trackArtist || root.player.identity : ""
                        elide: Text.ElideRight
                    }
                }
                MediaButtons { player: root.player }
            }
        }

        // Applications en zone de notification
        Flow {
            Layout.fillWidth: true
            visible: SystemTray.items.values.length > 0
            spacing: 6
            Repeater {
                model: SystemTray.items.values
                Rectangle {
                    id: trayItem
                    required property SystemTrayItem modelData
                    width: 36; height: 36; radius: 18
                    color: trayArea.containsMouse ? Theme.cardHi : Theme.card
                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 18
                        source: trayItem.modelData.icon
                    }
                    MouseArea {
                        id: trayArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            const it = trayItem.modelData
                            if (mouse.button === Qt.RightButton || it.onlyMenu) {
                                if (it.hasMenu) {
                                    const p = trayItem.mapToItem(null, 0, trayItem.height + 6)
                                    it.display(QsWindow.window, p.x, p.y)
                                }
                            } else {
                                it.activate()
                                Ui.close()
                            }
                        }
                    }
                }
            }
        }

        // Notifications
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 6
            Caps { text: "Notifications" + (Ui.notifications.length ? " · " + Ui.notifications.length : "") }
            Item { Layout.fillWidth: true }
            Caps {
                visible: Ui.notifications.length > 0
                text: "Clear"
                color: clearArea.containsMouse ? Theme.red : Theme.fg
                MouseArea { id: clearArea; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: Ui.clearNotifications() }
            }
        }
        Caps {
            visible: Ui.notifications.length === 0
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 6
            Layout.bottomMargin: 8
            text: "Nothing new"
            color: Theme.faint
        }
        ListView {
            id: notifs
            visible: Ui.notifications.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 300)
            clip: true
            spacing: 8
            model: Ui.notifications.slice().reverse()
            delegate: Rectangle {
                id: nd
                required property Notification modelData
                width: notifs.width
                height: card.implicitHeight + 24
                radius: 20
                color: ndArea.containsMouse ? Theme.cardHi : Theme.card
                MouseArea { id: ndArea; anchors.fill: parent; hoverEnabled: true; onClicked: { Ui.activate(nd.modelData); Ui.close() } }
                NotifCard {
                    id: card
                    n: nd.modelData
                    lines: 2
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                }
            }
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.med } }
            displaced: Transition { NumberAnimation { property: "y"; duration: Theme.med; easing.type: Easing.OutCubic } }
        }
    }

    // ── Wi-Fi ───────────────────────────────────────────────────────────────
    component WifiPage: ColumnLayout {
        spacing: 6
        property string asking: ""
        Component.onCompleted: if (root.wifi) root.wifi.scannerEnabled = true
        Component.onDestruction: if (root.wifi) root.wifi.scannerEnabled = false

        PageHeader {
            title: "Wi-Fi"
            switchOn: Networking.wifiEnabled
            onSwitched: Networking.wifiEnabled = !Networking.wifiEnabled
        }
        ListView {
            id: nets
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 520)
            clip: true
            spacing: 2
            model: root.wifi ? root.wifi.networks.values.slice().sort((a, b) =>
                (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength)) : []
            delegate: ColumnLayout {
                id: net
                required property WifiNetwork modelData
                readonly property bool open: modelData.security === WifiSecurityType.Open || modelData.security === WifiSecurityType.Owe
                width: nets.width
                spacing: 0
                Row_ {
                    Layout.fillWidth: true
                    icon: net.modelData.signalStrength > 0.66 ? "wifi" : net.modelData.signalStrength > 0.33 ? "wifi_2_bar" : "wifi_1_bar"
                    label: net.modelData.name
                    sub: net.modelData.connected ? "Connected"
                        : net.modelData.stateChanging ? "Connecting…"
                        : net.modelData.known ? "Saved" : ""
                    trailing: net.open ? "" : "lock"
                    highlight: net.modelData.connected
                    action: net.modelData.known ? "qr_code_2" : ""
                    onActed: { root.sharing = net.modelData.name; Ui.page = "share" }
                    onClicked: {
                        const n = net.modelData
                        if (n.connected) n.disconnect()
                        else if (n.known || net.open) n.connect()
                        else asking = asking === n.name ? "" : n.name
                    }
                }
                Rectangle {
                    visible: asking === net.modelData.name
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    Layout.margins: 4
                    radius: 22
                    color: Theme.card
                    border.color: Theme.line
                    TextInput {
                        id: psk
                        anchors { fill: parent; leftMargin: 18; rightMargin: 18 }
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        font.family: Theme.mono; font.pixelSize: 14
                        color: Theme.fg
                        focus: parent.visible
                        onVisibleChanged: if (visible) forceActiveFocus()
                        onAccepted: { net.modelData.connectWithPsk(text); text = ""; asking = "" }
                        Caps { visible: !psk.text; anchors.verticalCenter: parent.verticalCenter; text: "Password"; color: Theme.faint }
                    }
                }
            }
        }
    }

    // Le QR code qui connecte un téléphone à ce réseau, comme celui d'Android.
    component SharePage: ColumnLayout {
        id: share
        spacing: 6
        property string code
        property bool failed: false

        PageHeader { title: "Share Wi-Fi"; hasSwitch: false; back: "wifi" }
        Process {
            running: true
            command: ["sh", "-c", `
                for u in $(nmcli -t -f UUID,TYPE con show | sed -n 's/:802-11-wireless$//p'); do
                    [ "$(nmcli -e no -g 802-11-wireless.ssid con show "$u")" = "$1" ] || continue
                    nmcli -s -e no -g 802-11-wireless-security.key-mgmt,802-11-wireless.hidden,802-11-wireless-security.psk con show "$u"
                    exit
                done`, "sh", root.sharing]
            stdout: StdioCollector {
                onStreamFinished: {
                    const [type, hidden, psk] = text.split("\n"), esc = v => v.replace(/([\\;,":])/g, "\\$1")
                    share.failed = hidden === undefined || (type !== "" && !psk) // inconnu, ou d'entreprise : pas de mot de passe à donner
                    if (!share.failed) share.code = `WIFI:T:${type === "" ? "nopass" : type === "sae" ? "SAE" : "WPA"};S:${esc(root.sharing)};`
                        + (type ? `P:${esc(psk)};` : "") + (hidden === "yes" ? "H:true;" : "") + ";"
                }
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(315, qr.implicitHeight)
            QrCode { id: qr; anchors.centerIn: parent; visible: share.code !== ""; text: share.code }
            Caps { anchors.centerIn: parent; visible: share.failed; text: "This network can't be shared" }
        }
        Text {
            Layout.fillWidth: true
            Layout.topMargin: 6
            text: root.sharing
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            font.family: Theme.sans; font.pixelSize: 15; font.weight: Font.DemiBold
            color: Theme.fg
        }
        Caps {
            visible: !share.failed
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 10
            text: "Scan with your phone's camera"
        }
    }

    // ── Bluetooth ───────────────────────────────────────────────────────────
    component BtPage: ColumnLayout {
        spacing: 6
        Component.onCompleted: if (root.bt && root.bt.enabled) root.bt.discovering = true
        Component.onDestruction: if (root.bt) root.bt.discovering = false

        PageHeader {
            title: "Bluetooth"
            switchOn: root.bt && root.bt.enabled
            onSwitched: if (root.bt) root.bt.enabled = !root.bt.enabled
        }
        ListView {
            id: devs
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 520)
            clip: true
            spacing: 2
            model: Bluetooth.devices.values.filter(d => d.paired || d.name).sort((a, b) =>
                (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
            delegate: Row_ {
                id: dev
                required property BluetoothDevice modelData
                width: devs.width
                icon: modelData.icon && modelData.icon.includes("audio") ? "headphones"
                    : modelData.icon && modelData.icon.includes("input") ? "keyboard" : "bluetooth"
                label: modelData.name
                sub: modelData.state === BluetoothDeviceState.Connecting ? "Connecting…"
                    : modelData.connected ? "Connected" + (modelData.batteryAvailable ? " · " + Math.round(modelData.battery * 100) + "%" : "")
                    : modelData.pairing ? "Pairing…"
                    : modelData.paired ? "Paired" : ""
                highlight: modelData.connected
                onClicked: {
                    const d = modelData
                    if (d.connected) d.disconnect()
                    else if (d.paired) d.connect()
                    else d.pair()
                }
            }
        }
    }

    // ── Son ─────────────────────────────────────────────────────────────────
    component SoundPage: ColumnLayout {
        spacing: 6
        readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
        readonly property var streams: nodes.filter(n => n.isStream && !n.isSink)
        PwObjectTracker { objects: parent.streams }

        PageHeader { title: "Sound"; hasSwitch: false }
        Caps { text: "Output"; Layout.topMargin: 4 }
        Repeater {
            model: parent.nodes.filter(n => n.isSink && !n.isStream)
            Row_ {
                required property PwNode modelData
                Layout.fillWidth: true
                icon: modelData.name.includes("bluez") ? "headphones" : modelData.name.includes("hdmi") ? "tv" : "speaker"
                label: modelData.description || modelData.name
                highlight: Pipewire.defaultAudioSink === modelData
                onClicked: Pipewire.preferredDefaultAudioSink = modelData
            }
        }
        Caps { text: "Input"; Layout.topMargin: 8 }
        Repeater {
            model: parent.nodes.filter(n => !n.isSink && !n.isStream)
            Row_ {
                required property PwNode modelData
                Layout.fillWidth: true
                icon: "mic"
                label: modelData.description || modelData.name
                highlight: Pipewire.defaultAudioSource === modelData
                onClicked: Pipewire.preferredDefaultAudioSource = modelData
            }
        }
        Caps { text: "Apps"; Layout.topMargin: 8; visible: parent.streams.length > 0 }
        Repeater {
            model: parent.streams
            ColumnLayout {
                id: stream
                required property PwNode modelData
                Layout.fillWidth: true
                spacing: 4
                Caps {
                    text: stream.modelData.properties["application.name"] || stream.modelData.description || stream.modelData.name
                    color: Theme.fg
                }
                Slider {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    icon: stream.modelData.audio.muted ? "volume_off" : "graphic_eq"
                    value: stream.modelData.audio.muted ? 0 : stream.modelData.audio.volume
                    onMoved: v => { stream.modelData.audio.muted = false; stream.modelData.audio.volume = v }
                    onIconClicked: stream.modelData.audio.muted = !stream.modelData.audio.muted
                }
            }
        }
    }

    // ── Briques ─────────────────────────────────────────────────────────────
    component PageHeader: RowLayout {
        property string title
        property bool switchOn: false
        property bool hasSwitch: true
        property string back: "main"
        signal switched()
        Layout.fillWidth: true
        Layout.bottomMargin: 8
        spacing: 8
        IconButton { icon: "arrow_back"; size: 36; onClicked: Ui.page = parent.back }
        DotText {
            Layout.fillWidth: true
            text: parent.title
            font.pixelSize: 28
            color: Theme.fg
        }
        Rectangle {
            visible: parent.hasSwitch
            width: 46; height: 26; radius: 13
            color: parent.switchOn ? Theme.fg : Theme.card
            Behavior on color { ColorAnimation { duration: Theme.fast } }
            Rectangle {
                width: 18; height: 18; radius: 9
                y: 4
                x: parent.parent.switchOn ? parent.width - width - 4 : 4
                color: parent.parent.switchOn ? Theme.bg : Theme.dim
                Behavior on x { NumberAnimation { duration: Theme.med; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emph } }
            }
            MouseArea { anchors.fill: parent; onClicked: parent.parent.switched() }
        }
    }

    // Ligne de liste : icône, nom, état.
    component Row_: Rectangle {
        id: r
        property string icon
        property string label
        property string sub
        property string trailing
        property string action // un bouton à droite, à la place de trailing
        property bool highlight
        signal clicked()
        signal acted()
        implicitHeight: 52
        radius: 18
        color: area.containsMouse ? Theme.card : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12; anchors.rightMargin: r.action ? 52 : 14
            spacing: 12
            Rectangle {
                Layout.preferredWidth: 32; Layout.preferredHeight: 32
                radius: 16
                color: r.highlight ? Theme.fg : Theme.card
                Icon { anchors.centerIn: parent; text: r.icon; size: 17; fill: r.highlight ? 1 : 0; color: r.highlight ? Theme.bg : Theme.fg }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    Layout.fillWidth: true
                    text: r.label
                    elide: Text.ElideRight
                    font.family: Theme.sans; font.pixelSize: 13; font.weight: r.highlight ? Font.DemiBold : Font.Normal
                    color: Theme.fg
                }
                Caps { visible: r.sub !== ""; text: r.sub; font.pixelSize: 9; color: r.highlight ? Theme.red : Theme.dim }
            }
            Icon { visible: r.trailing !== "" && !r.action; text: r.trailing; size: 14; color: Theme.faint }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: r.clicked() }
        IconButton {
            visible: r.action !== ""
            anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
            icon: r.action; size: 40; tint: Theme.dim
            onClicked: r.acted()
        }
    }

    // Tuile de réglage rapide : un clic bascule, la flèche ouvre la page.
    component Tile: Rectangle {
        id: t
        property string icon
        property string label
        property string sub
        property bool on
        property bool more: false
        signal toggled()
        signal opened()
        Layout.fillWidth: true
        implicitHeight: 62
        radius: 31
        color: on ? Theme.fg : area.containsMouse ? Theme.cardHi : Theme.card
        Behavior on color { ColorAnimation { duration: Theme.med } }
        scale: area.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast } }

        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: t.toggled() }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 18; anchors.rightMargin: t.more ? 6 : 16
            spacing: 10
            Icon { text: t.icon; size: 20; fill: t.on ? 1 : 0; color: t.on ? Theme.bg : Theme.fg }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    Layout.fillWidth: true
                    text: t.label
                    elide: Text.ElideRight
                    font.family: Theme.sans; font.pixelSize: 13; font.weight: Font.Medium
                    color: t.on ? Theme.bg : Theme.fg
                    Behavior on color { ColorAnimation { duration: Theme.med } }
                }
                Caps {
                    Layout.fillWidth: true
                    text: t.sub
                    elide: Text.ElideRight
                    font.pixelSize: 9
                    color: t.on ? "#5a5a5e" : Theme.dim
                }
            }
            Rectangle {
                visible: t.more
                Layout.preferredWidth: 50; Layout.preferredHeight: 50
                radius: 25
                color: moreArea.containsMouse ? (t.on ? "#d8d8d8" : Theme.line) : "transparent"
                Icon { anchors.centerIn: parent; text: "chevron_right"; size: 26; color: t.on ? Theme.bg : Theme.dim }
                MouseArea { id: moreArea; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: t.opened() }
            }
        }
    }

    // Curseur épais : remplissage blanc, glisser ou molette.
    component Slider: Rectangle {
        id: s
        property real value: 0
        property string icon
        property bool hasMore: false
        signal moved(real v)
        signal iconClicked()
        signal more()
        implicitHeight: 46
        radius: height / 2
        color: Theme.card
        clip: true

        Rectangle {
            width: Math.max(s.height, s.value * s.width)
            height: s.height
            radius: s.radius
            color: Theme.fg
            Behavior on width { enabled: !drag.pressed; NumberAnimation { duration: Theme.fast } }
        }
        MouseArea {
            id: drag
            anchors.fill: parent
            anchors.rightMargin: s.hasMore ? s.height : 0
            function set(x) { s.moved(Math.max(0, Math.min(1, x / width))) }
            onPressed: m => set(m.x)
            onPositionChanged: m => { if (pressed) set(m.x) }
            onWheel: w => s.moved(Math.max(0, Math.min(1, s.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
        }
        Icon {
            x: (s.height - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            text: s.icon; size: 19; fill: 1
            color: Theme.bg
            MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: s.iconClicked() }
        }
        Caps {
            anchors { right: parent.right; rightMargin: s.hasMore ? s.height + 2 : 18; verticalCenter: parent.verticalCenter }
            text: Math.round(s.value * 100)
            color: s.value > 0.88 ? Theme.bg : Theme.dim
        }
        IconButton {
            visible: s.hasMore
            anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
            size: s.height - 10
            icon: "chevron_right"
            tint: Theme.dim
            onClicked: s.more()
        }
    }
}
