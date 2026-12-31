// Control center (SUPER + A): Wi-Fi, Bluetooth, night light, output, microphone, power,
// system updates, media player.
// Slides down from the top right of the active screen. Commands:
//   quickshell -p ~/.config/panels ipc call control-center toggle
//   quickshell -p ~/.config/panels ipc call control-center goTo wifi|bluetooth|sink|source|home
//
// Keys, home:  arrows = move, Enter = open, +/- = volume, M = mute
//              on the player: Enter = play / pause, Left/Right = previous / next
//       menus: Up/Down = move, Enter = select, Esc / Backspace = back
//              Up from the first row = back button, then Right = on/off button
//       Wi-Fi, Bluetooth: Left = back
//       audio: Left/Right = volume, M = mute
//       power: Left = back, Enter twice to log out, restart or shut down

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "../shared"

Scope {
    id: root
    required property var notifications // Notifications.qml

    // @config Panels: Control center
    // Settings
    readonly property int panelWidth: 400
    readonly property int rowHeight: 34
    readonly property int maxWifiRows: 8 // Bluetooth too
    readonly property real volumeStep: 0.05

    property bool shown: false
    property string page: "home" // home | wifi | bluetooth | sink | source | power
    property int selected: 0 // in a menu: -1 = back button, -2 = on/off button
    readonly property int firstRow: page === "home" ? 0 : -1
    property string error: ""

    readonly property var tileRows: [["power", "notifications"], ["wifi", "bluetooth"], ["night", "updates"], ["sink", "source"], ["player"]]
    readonly property var tiles: [].concat(...tileRows)
    property int tileColumn: 0 // kept when crossing a full-width tile
    readonly property int rowCount: page === "home" ? tiles.length - (player ? 0 : 1)
        : page === "wifi" ? networks.length
        : page === "bluetooth" ? btRows.length
        : page === "power" ? powerActions.length : devicesOf(page).length

    function open(name) {
        if (!shown)
            win.toFocusedScreen();
        go(name);
        refreshAudio();
        nightCheck.running = true;
        updateCheck.running = true;
        shown = true;
    }
    function close() {
        cancelPassword();
        shown = false;
    }
    function go(name) {
        if (name === "player") { // no menu, only play / pause
            playPause();
            return;
        }
        if (name === "updates") { // opens the ML4W update terminal
            close();
            Quickshell.execDetached(["bash", "-c", updateScript]);
            return;
        }
        if (name === "notifications") { // has its own panel
            close();
            notifications.openFrom(true);
            return;
        }
        if (name === "night") { // no menu, only on/off
            toggleNight();
            return;
        }
        const from = page;
        cancelPassword();
        error = "";
        page = name;
        if (name === "home")
            selected = tiles.includes(from) ? tiles.indexOf(from) : tiles.indexOf("wifi");
        else if (name === "wifi") {
            updateNetworks();
            selected = 0;
        } else if (name === "bluetooth") {
            btSearch = false;
            updateBluetooth();
            selected = 0;
        } else if (name === "power")
            selected = 0;
        else
            selected = Math.max(0, devicesOf(name).findIndex(d => d.current));
    }
    function move(delta) {
        if (selected === -2 && delta === 0 && page !== "home")
            return; // on/off stays selected when a list changes
        selected = Math.max(firstRow, Math.min(rowCount - 1, selected + delta));
    }
    function moveTile(rows, columns) { // arrows on the home page
        const y = tileRows.findIndex(row => row.includes(tiles[selected]));
        const row = tileRows[y];
        const x = row.indexOf(tiles[selected]);
        if (row.length > 1)
            tileColumn = Math.max(0, Math.min(row.length - 1, x + columns));
        const next = tileRows[y + rows];
        if (!next || (next[0] === "player" && !player))
            selected = tiles.indexOf(row[Math.min(tileColumn, row.length - 1)]);
        else
            selected = tiles.indexOf(next[Math.min(tileColumn, next.length - 1)]);
    }
    function switchPage() { // on/off button of the open menu
        if (page === "wifi")
            Networking.wifiEnabled = !Networking.wifiEnabled;
        else if (page === "bluetooth")
            toggleBluetooth();
        else if (page === "sink" || page === "source")
            toggleMute(nodeFor(page));
    }

    Connections { // back button of the notifications
        target: root.notifications
        function onBack() {
            root.open("home");
            root.selected = root.tiles.indexOf("notifications");
        }
    }

    IpcHandler {
        target: "control-center"
        function toggle(): void { root.shown ? root.close() : root.open("home"); }
        function goTo(page: string): void {
            root.open(!["night", "updates", "notifications", "player"].includes(page) && root.tiles.includes(page) ? page : "home");
        }
        function close(): void { root.close(); }
    }

    // ---------------------------------------------------------------- Audio

    property bool aec: false
    property var devices: []
    readonly property var sinkNode: Pipewire.defaultAudioSink
    readonly property var sourceNode: Pipewire.defaultAudioSource

    // Volumes are only readable / writable on tracked nodes
    PwObjectTracker { objects: [root.sinkNode, root.sourceNode] }

    function devicesOf(kind) { return devices.filter(d => d.kind === kind); }
    function currentDevice(kind) {
        const d = devices.find(x => x.kind === kind && x.current);
        return d ? d.desc : "No device";
    }
    function nodeFor(kind) { return kind === "sink" ? sinkNode : sourceNode; }
    function volumeOf(node) { return node && node.audio ? node.audio.volume : 0; }
    function isMuted(node) { return !!(node && node.audio && node.audio.muted); }
    function setVolume(node, v) {
        if (node && node.audio)
            node.audio.volume = Math.max(0, Math.min(1, v));
    }
    function toggleMute(node) {
        if (node && node.audio)
            node.audio.muted = !node.audio.muted;
    }
    function refreshAudio() {
        if (!lister.running)
            lister.running = true;
    }
    function chooseDevice(dev) {
        if (!dev || setter.running)
            return;
        error = "";
        setter.command = [Quickshell.shellPath("control-center/audio.sh"), "set", dev.kind, dev.name];
        setter.running = true;
    }

    Process {
        id: lister
        command: [Quickshell.shellPath("control-center/audio.sh"), "list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    root.aec = r.aec;
                    // Unchanged list: keep the rows as they are
                    if (JSON.stringify(r.devices) !== JSON.stringify(root.devices))
                        root.devices = r.devices;
                    root.move(0);
                } catch (e) {
                    root.error = "Could not read audio devices";
                }
            }
        }
    }
    Process {
        id: setter
        onExited: code => {
            if (code !== 0)
                root.error = "Could not switch device";
            root.refreshAudio();
        }
    }

    // ---------------------------------------------------------------- Wi-Fi

    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wifiCurrent: wifi ? wifi.networks.values.find(n => n.connected) ?? null : null
    readonly property bool wifiBusy: !!wifi && wifi.state === ConnectionState.Connecting
    property var networks: []      // sorted snapshot, so rows do not jump around
    property var pending: null     // network being connected
    property var passwordFor: null // network waiting for its password

    // Networks are only searched while the Wi-Fi menu is open
    Binding {
        target: root.wifi
        when: root.wifi !== null
        property: "scannerEnabled"
        value: root.shown && root.page === "wifi" && Networking.wifiEnabled
    }

    function updateNetworks() {
        const list = wifi && Networking.wifiEnabled ? wifi.networks.values.filter(n => n && n.name) : [];
        const rank = n => (n.connected ? 2 : 0) + (n.known ? 1 : 0);
        // Signal in steps: small variations do not reorder the list
        list.sort((a, b) => rank(b) - rank(a)
            || bars(b) - bars(a)
            || a.name.localeCompare(b.name));
        if (list.length === networks.length && list.every((n, i) => n === networks[i]))
            return;
        const keep = page === "wifi" ? networks[selected] : null;
        networks = list;
        if (page === "wifi" && selected >= 0) {
            const i = keep ? list.indexOf(keep) : -1;
            selected = Math.max(0, i >= 0 ? i : Math.min(selected, list.length - 1));
        }
    }
    function bars(n) { return n ? Math.max(1, Math.min(4, Math.ceil(n.signalStrength * 4))) : 1; }
    function isOpen(n) { return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe; }
    function usesPassword(n) {
        return n.security === WifiSecurityType.WpaPsk
            || n.security === WifiSecurityType.Wpa2Psk
            || n.security === WifiSecurityType.Sae;
    }
    function chooseNetwork(n) {
        if (!n || n.connected || n.stateChanging)
            return;
        cancelPassword();
        error = "";
        if (n.known || isOpen(n)) {
            pending = n;
            n.connect();
        } else if (usesPassword(n)) {
            passwordFor = n;
        } else {
            error = "This network needs a login: use nmtui";
        }
    }
    function submitPassword(psk) {
        const n = passwordFor;
        if (!n)
            return;
        if (psk.length < 8) {
            error = "The password has at least 8 characters";
            return;
        }
        error = "";
        pending = n;
        passwordFor = null;
        n.connectWithPsk(psk);
    }
    function cancelPassword() { passwordFor = null; }

    Connections {
        target: root.pending
        function onConnectionFailed(reason) {
            const n = root.pending;
            root.pending = null;
            const secret = reason === ConnectionFailReason.NoSecrets
                || reason === ConnectionFailReason.WifiAuthTimeout;
            root.error = (secret ? "Wrong password for " : "Could not connect to ") + n.name;
            if (secret && root.usesPassword(n) && root.shown && root.page === "wifi")
                root.passwordFor = n;
        }
        function onConnectedChanged() {
            if (root.pending && root.pending.connected)
                root.pending = null;
            root.updateNetworks();
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.shown
        onTriggered: {
            root.refreshAudio(); // devices plugged / unplugged
            if (!nightDelay.running)
                nightCheck.running = true; // SUPER + SHIFT + H
        }
    }
    Timer {
        interval: 500
        repeat: true
        running: root.shown && root.page === "wifi"
        onTriggered: root.updateNetworks()
    }

    // ----------------------------------------------------------- Bluetooth

    readonly property var bt: Bluetooth.defaultAdapter
    readonly property bool btOn: !!bt && bt.enabled
    readonly property var btConnected: btOn ? bt.devices.values.filter(d => d && d.connected) : []
    property var btPaired: []      // snapshots, so rows do not jump around
    property var btFound: []
    readonly property var btRows: btOn ? [...btPaired, "search", ...btFound] : []
    property var btPending: null   // device being paired or connected
    property bool btSearch: false  // "Pair new device" is active
    readonly property bool btSearching: btSearch && btOn && shown && page === "bluetooth"

    onBtSearchingChanged: {
        if (bt)
            bt.discovering = btSearching;
        if (btSearching)
            btSearchEnd.restart();
        updateBluetooth();
    }
    onBtOnChanged: updateBluetooth()

    function toggleBluetooth() {
        error = "";
        btSearch = false;
        if (!bt || bt.state === BluetoothAdapterState.Blocked)
            Quickshell.execDetached(["sh", "-c", "rfkill unblock bluetooth && sleep 1 && bluetoothctl power on"]);
        else
            bt.enabled = !bt.enabled;
    }
    function updateBluetooth() {
        const all = btOn ? bt.devices.values.filter(d => d) : [];
        const known = all.filter(d => d.paired).sort((a, b) => a.name.localeCompare(b.name));
        // Only devices that give a name; the order of appearance is kept
        const seen = all.filter(d => !d.paired && (d === btPending || (btSearching && d.deviceName)));
        const found = [...btFound.filter(d => seen.includes(d)), ...seen.filter(d => !btFound.includes(d))];
        const same = (a, b) => a.length === b.length && a.every((d, i) => d === b[i]);
        if (same(known, btPaired) && same(found, btFound))
            return;
        const keep = page === "bluetooth" && selected >= 0 ? btRows[selected] : null;
        btPaired = known;
        btFound = found;
        if (keep) {
            const i = btRows.indexOf(keep);
            selected = i >= 0 ? i : Math.max(0, Math.min(selected, btRows.length - 1));
        }
    }
    function btBusy(d) {
        return d.pairing || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting;
    }
    function chooseBluetooth(d) {
        if (d === "search") {
            error = "";
            btSearch = !btSearch;
            return;
        }
        if (!d || btBusy(d))
            return;
        error = "";
        if (d.connected) {
            d.disconnect();
            return;
        }
        btPending = d;
        btSearch = false; // searching slows the connection down
        if (d.paired)
            d.connect();
        else
            d.pair(); // then connected below; codes are asked by blueman
    }

    Connections {
        target: root.btPending
        function onPairedChanged() {
            const d = root.btPending;
            if (d.paired) {
                d.trusted = true; // may reconnect by itself later
                d.connect();
            }
            root.updateBluetooth();
        }
        function onPairingChanged() { btCheck.restart(); }
        function onStateChanged() { btCheck.restart(); }
    }
    // Failures are not announced: the state is read once it has settled
    Timer {
        id: btCheck
        interval: 1500
        onTriggered: {
            const d = root.btPending;
            if (!d || root.btBusy(d))
                return;
            if (!d.connected)
                root.error = (d.paired ? "Could not connect to " : "Could not pair with ") + d.name;
            root.btPending = null;
            root.updateBluetooth();
        }
    }
    Timer { id: btSearchEnd; interval: 60000; onTriggered: root.btSearch = false }
    Timer {
        interval: 500
        repeat: true
        running: root.shown && root.page === "bluetooth"
        onTriggered: root.updateBluetooth()
    }

    // ---------------------------------------------------------- Night light

    // Same script as SUPER + SHIFT + H: hyprsunset running = on
    readonly property string nightScript: Quickshell.env("HOME") + "/.config/ml4w/scripts/ml4w-toggle-hyprsunset"
    property bool nightOn: false

    function toggleNight() {
        if (nightDelay.running)
            return;
        nightOn = !nightOn; // shown at once, then checked
        Quickshell.execDetached([nightScript]);
        nightDelay.start();
    }
    Process {
        id: nightCheck
        command: ["pgrep", "-x", "hyprsunset"]
        running: true
        onExited: code => { if (!nightDelay.running) root.nightOn = code === 0; }
    }
    Timer { id: nightDelay; interval: 600; onTriggered: nightCheck.running = true }

    // ------------------------------------------------------------- Updates

    // Same scripts as the ML4W status bar
    readonly property string updateScript: Quickshell.env("HOME") + "/.config/ml4w/settings/installupdates.sh"
    property int updateCount: -1 // -1 = not known yet

    Process {
        id: updateCheck
        command: [Quickshell.env("HOME") + "/.config/ml4w/scripts/ml4w-check-system-updates"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                // Nothing is printed when there is no update
                try { root.updateCount = text.trim() ? parseInt(JSON.parse(text).text) || 0 : 0; }
                catch (e) { root.updateCount = 0; }
            }
        }
    }
    Timer { interval: 30 * 60 * 1000; repeat: true; running: true; onTriggered: updateCheck.running = true }

    // --------------------------------------------------------- Media player

    // playerctld only mirrors the other players
    readonly property var players: Mpris.players.values.filter(p => p && p.trackTitle && !p.dbusName.includes("playerctld"))
    readonly property var playing: players.find(p => p.isPlaying) ?? null
    property var lastPlayer: null // stays shown when paused
    readonly property var player: playing ?? (players.includes(lastPlayer) ? lastPlayer : players[0] ?? null)

    onPlayingChanged: if (playing) lastPlayer = playing
    onRowCountChanged: move(0) // the selected row may be gone

    function playPause() { if (player && player.canTogglePlaying) player.togglePlaying(); }
    function previousTrack() { if (player && player.canGoPrevious) player.previous(); }
    function nextTrack() { if (player && player.canGoNext) player.next(); }
    function clockTime(s) {
        s = Math.max(0, Math.floor(s));
        const pad = n => String(n).padStart(2, "0");
        const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60;
        return (h ? h + ":" + pad(m) : m) + ":" + pad(s % 60);
    }
    // Players do not announce their position: it is read again while visible
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.shown && root.page === "home" && root.playing !== null
        onTriggered: if (root.player) root.player.positionChanged()
    }

    // ---------------------------------------------------------------- Power

    // Same script as the ML4W power menu (SUPER + CTRL + P)
    readonly property string powerScript: Quickshell.env("HOME") + "/.config/ml4w/scripts/ml4w-power"
    readonly property var powerActions: [
        { id: "lock",     text: "Lock",      option: "-l", confirm: false },
        { id: "sleep",    text: "Sleep",     option: "-s", confirm: false },
        { id: "logout",   text: "Log out",   option: "-e", confirm: true },
        { id: "restart",  text: "Restart",   option: "-r", confirm: true },
        { id: "shutdown", text: "Shut down", option: "-p", confirm: true }
    ]
    property string armed: "" // action waiting for its confirmation

    onSelectedChanged: armed = ""
    onPageChanged: armed = ""
    onShownChanged: armed = ""

    function choosePower(action) {
        if (!action)
            return;
        if (action.confirm && armed !== action.id) {
            armed = action.id;
            disarm.restart();
            return;
        }
        close();
        powerRun.command = [powerScript, action.option];
        powerRun.start();
    }
    Timer { id: disarm; interval: 4000; onTriggered: root.armed = "" }
    // Leaves time for the panel to leave the screen
    Timer {
        id: powerRun
        property var command: []
        interval: Style.closeMs + 100
        onTriggered: Quickshell.execDetached(command)
    }

    // -------------------------------------------------------------- Battery

    readonly property int lowBattery: 20 // shown in red from this level, on battery

    function duration(s) {
        const m = Math.round(s / 60), h = Math.floor(m / 60);
        return h ? h + " h " + String(m % 60).padStart(2, "0") : m + " min";
    }
    // level: 0 to 1; seconds: remaining time, 0 = unknown
    function batteryStatus(level, state, onBattery, seconds) {
        const percent = Math.round(level * 100);
        const charging = state === UPowerDeviceState.Charging;
        // Absurd values are given when almost nothing is drawn
        const left = seconds >= 60 && seconds < 48 * 3600 ? duration(seconds) + " left" : "";
        const what = charging ? (left ? "Charging, " + left : "Charging")
            : !onBattery ? (state === UPowerDeviceState.Discharging ? "Plugged in, discharging" : "Plugged in")
            : left || "On battery";
        const step = Math.round(percent / 10); // one icon every 10 %
        return {
            text: percent + " %  ·  " + what,
            low: onBattery && percent <= lowBattery,
            icon: charging || !onBattery ? 0xF0084 : step >= 10 ? 0xF0079 : step < 1 ? 0xF008E : 0xF0079 + step
        };
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // ---------------------------------------------------------------- Style

    readonly property var glyphs: ({
        wifi: 0xF05A9, wifiOff: 0xF05AA,
        bluetooth: 0xF00AF, bluetoothOff: 0xF00B2, plus: 0xF0415,
        sink: 0xF057E, sinkOff: 0xF0581,
        night: 0xF0594, nightOff: 0xF0594,
        source: 0xF036C, sourceOff: 0xF036D,
        power: 0xF0425, sleep: 0xF0904, logout: 0xF0343, restart: 0xF0709, shutdown: 0xF0425,
        notifications: 0xF009A, notificationsOff: 0xF009B,
        previous: 0xF04AE, next: 0xF04AD, play: 0xF040A, pause: 0xF03E4, music: 0xF0387,
        lock: 0xF033E, back: 0xF0141, forward: 0xF0142,
        bars1: 0xF091F, bars2: 0xF0922, bars3: 0xF0925, bars4: 0xF0928
    })

    component Icon: Text {
        property string name
        text: String.fromCodePoint(root.glyphs[name] ?? 0x20)
        color: Style.primary
        font.family: Style.iconFamily
        font.pixelSize: 20
    }
    component Click: MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
    }

    // Home tile: opens its menu (night light has none: on/off)
    component Tile: Rectangle {
        id: tile
        required property string name
        required property string title
        required property string status
        required property bool on
        property string image: "" // file used instead of the icon font
        readonly property int index: root.tiles.indexOf(name)

        height: 64
        color: root.selected === index ? Style.selection : Style.field

        Click {
            hoverEnabled: true
            onPositionChanged: root.selected = tile.index
            onClicked: root.go(tile.name)
        }
        Rectangle {
            id: badge
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 40; height: 40
            color: tile.on ? Style.primary : Qt.alpha(Style.primary, 0.15)
            Icon {
                anchors.centerIn: parent
                visible: tile.image === ""
                name: tile.on ? tile.name : tile.name + "Off"
                color: tile.on ? Style.on_primary : Style.primary
            }
            Image {
                anchors.centerIn: parent
                visible: tile.image !== ""
                source: tile.image
                width: 22; height: 22
                sourceSize: Qt.size(44, 44)
                layer.enabled: visible
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: tile.on ? Style.on_primary : Style.primary
                }
            }
        }
        Column {
            anchors.left: badge.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            Label { text: tile.title; font.weight: Font.DemiBold }
            Label {
                width: parent.width
                text: tile.status
                elide: Text.ElideRight
                font.pixelSize: 13
                opacity: 0.75
            }
        }
    }

    component PlayerButton: Item {
        id: playerButton
        property alias name: glyph.name
        property alias size: glyph.font.pixelSize
        property bool usable: true
        signal clicked
        width: 40; height: 32
        Icon {
            id: glyph
            anchors.centerIn: parent
            opacity: playerButton.usable ? 1 : 0.3
        }
        Click {
            enabled: playerButton.usable
            onClicked: playerButton.clicked()
        }
    }

    component Player: Rectangle {
        id: media
        readonly property var player: root.player
        readonly property int index: root.tiles.indexOf("player")
        readonly property bool timed: !!player && player.lengthSupported && player.positionSupported && player.length > 0
        readonly property real progress: seekArea.pressed ? seekArea.target
            : timed ? Math.max(0, Math.min(1, player.position / player.length)) : 0

        visible: player !== null
        width: parent.width
        height: timed ? 138 : 108
        color: root.selected === index ? Style.selection : Style.field

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: root.selected = media.index
        }
        Rectangle {
            id: cover
            x: 12; y: 12
            width: 84; height: 84
            color: Qt.alpha(Style.primary, 0.15)
            Icon { anchors.centerIn: parent; name: "music"; font.pixelSize: 34 }
            Image {
                anchors.fill: parent
                source: media.player ? media.player.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize.height: 168
                asynchronous: true
            }
        }
        Column {
            anchors.left: cover.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 12
            Label {
                width: parent.width
                text: media.player ? media.player.trackTitle : ""
                elide: Text.ElideRight
                maximumLineCount: 1
                font.weight: Font.DemiBold
            }
            Label {
                width: parent.width
                text: media.player ? media.player.trackArtist || media.player.identity : ""
                elide: Text.ElideRight
                maximumLineCount: 1
                font.pixelSize: 13
                opacity: 0.75
            }
        }
        Row {
            anchors.left: cover.right
            anchors.right: parent.right
            y: 64
            leftPadding: (width - 3 * 40 - 2 * spacing) / 2
            spacing: 16
            PlayerButton {
                name: "previous"; size: 26
                usable: !!media.player && media.player.canGoPrevious
                onClicked: root.previousTrack()
            }
            PlayerButton {
                name: media.player && media.player.isPlaying ? "pause" : "play"; size: 32
                usable: !!media.player && media.player.canTogglePlaying
                onClicked: root.playPause()
            }
            PlayerButton {
                name: "next"; size: 26
                usable: !!media.player && media.player.canGoNext
                onClicked: root.nextTrack()
            }
        }
        Item {
            visible: media.timed
            x: 12; y: 104
            width: parent.width - 24
            height: 26
            Label {
                id: elapsed
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: 12
                text: media.timed ? root.clockTime(media.progress * media.player.length) : ""
            }
            Label {
                id: total
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: 12
                text: media.timed ? root.clockTime(media.player.length) : ""
            }
            Item {
                anchors.left: elapsed.right
                anchors.right: total.left
                anchors.margins: 10
                height: parent.height
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: 4
                    color: Qt.alpha(Style.primary, 0.25)
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width * media.progress; height: 4
                    color: Style.primary
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: seekArea.enabled
                    x: (parent.width - width) * media.progress
                    width: 6; height: 14
                    color: Style.primary
                }
                // The player jumps when the button is released
                Click {
                    id: seekArea
                    property real target: 0
                    function aim(x) { target = Math.max(0, Math.min(1, x / width)); }
                    enabled: media.timed && media.player.canSeek
                    onPressed: mouse => aim(mouse.x)
                    onPositionChanged: mouse => { if (pressed) aim(mouse.x); }
                    onReleased: if (media.timed) media.player.position = target * media.player.length
                }
            }
        }
    }

    component Header: Item {
        id: header
        required property string title
        property string action: ""

        width: parent.width
        height: root.rowHeight
        // Back button only: the on/off on the right is not part of it
        Rectangle {
            id: backArea
            width: backTitle.x + backTitle.width + 12
            height: parent.height
            color: Style.selection
            visible: root.selected === -1
        }
        Icon {
            id: chevron
            x: 4
            anchors.verticalCenter: parent.verticalCenter
            name: "back"
        }
        Label {
            id: backTitle
            anchors.left: chevron.right
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            text: header.title
            color: Style.primary
            font.pixelSize: 13
            font.weight: Font.DemiBold
            font.letterSpacing: 1.5
        }
        Click {
            anchors.fill: backArea
            hoverEnabled: true
            onPositionChanged: root.selected = -1
            onClicked: root.go("home")
        }
        Rectangle {
            visible: header.action !== ""
            anchors.right: parent.right
            width: 56
            height: parent.height
            color: root.selected === -2 ? Style.selection : "transparent"
            Label {
                anchors.centerIn: parent
                text: header.action
                color: Style.primary
                font.weight: Font.DemiBold
            }
            Click {
                hoverEnabled: true
                onPositionChanged: root.selected = -2
                onClicked: root.switchPage()
            }
        }
    }

    component VolumeSlider: Item {
        id: slider
        required property string kind
        readonly property var node: root.nodeFor(kind)
        readonly property real volume: root.volumeOf(node)
        readonly property bool muted: root.isMuted(node)

        width: parent.width
        height: root.rowHeight

        Item {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.right: percent.left
            height: parent.height
            opacity: slider.muted ? 0.4 : 1

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 4
                color: Qt.alpha(Style.primary, 0.25)
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * Math.min(1, slider.volume); height: 4
                color: Style.primary
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: (parent.width - width) * Math.min(1, slider.volume)
                width: 6; height: 18
                color: Style.primary
            }
            Click {
                function apply(x) { root.setVolume(slider.node, x / width); }
                onPressed: mouse => apply(mouse.x)
                onPositionChanged: mouse => { if (pressed) apply(mouse.x); }
                onWheel: wheel => root.setVolume(slider.node,
                    slider.volume + (wheel.angleDelta.y > 0 ? 1 : -1) * root.volumeStep)
            }
        }
        Label {
            id: percent
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 62
            horizontalAlignment: Text.AlignRight
            text: slider.muted ? "Muted" : Math.round(slider.volume * 100) + " %"
            Click { onClicked: root.toggleMute(slider.node) }
        }
    }

    // Live level: what the microphone hears, what the output plays.
    // The device is only listened to while its menu is open.
    component LevelMeter: Item {
        id: meter
        required property string kind
        readonly property var node: root.nodeFor(kind)
        // Peaks use the same scale as the volume: 0.1 = -60 dB, 1 = 0 dB.
        // The output is measured before its volume, the microphone after.
        readonly property real peak: root.isMuted(node) ? 0
            : monitor.peak * (kind === "sink" ? root.volumeOf(node) : 1)
        property real level: monitor.enabled ? Math.max(0, Math.min(1, (peak - 0.1) / 0.9)) : 0
        Behavior on level { NumberAnimation { duration: 80 } }

        width: parent.width
        height: 20

        PwNodePeakMonitor {
            id: monitor
            node: meter.node
            enabled: root.shown && root.page === meter.kind
        }
        Item {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.right: levelTitle.left
            height: parent.height
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 4
                color: Qt.alpha(Style.primary, 0.25)
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * meter.level; height: 4
                color: Style.primary
            }
        }
        Label {
            id: levelTitle
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 62
            horizontalAlignment: Text.AlignRight
            text: "Level"
            font.pixelSize: 13
            opacity: 0.7
        }
    }

    // Menu row: dot when active, text, then whatever is put on the right
    component Row_: Rectangle {
        id: row
        required property int index
        property bool current: false
        property string text
        default property alias extra: right.data
        signal clicked

        height: root.rowHeight
        color: root.selected === index ? Style.selection : "transparent"

        Click {
            hoverEnabled: true
            onPositionChanged: root.selected = row.index
            onClicked: row.clicked()
        }
        Rectangle {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 8; height: 8; radius: 4
            color: Style.primary
            visible: row.current
        }
        Label {
            anchors.left: parent.left
            anchors.leftMargin: 28
            anchors.right: right.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: row.text
            elide: Text.ElideRight
            font.weight: row.current ? Font.DemiBold : Font.Normal
        }
        Row {
            id: right
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
        }
    }

    component AudioPage: Column {
        id: audioPage
        required property string kind
        required property string title
        readonly property var node: root.nodeFor(kind)

        visible: root.page === kind
        width: parent.width
        spacing: 8

        Header {
            title: audioPage.title
            action: root.isMuted(audioPage.node) ? "Off" : "On"
        }
        Column {
            width: parent.width
            Repeater {
                model: root.devicesOf(audioPage.kind)
                Row_ {
                    required property var modelData
                    width: audioPage.width
                    text: modelData.desc
                    current: modelData.current
                    onClicked: root.chooseDevice(modelData)
                }
            }
        }
        VolumeSlider { kind: audioPage.kind }
        LevelMeter { kind: audioPage.kind }
        Label {
            visible: root.aec
            text: "Echo cancellation on"
            leftPadding: 10
            font.pixelSize: 13
            opacity: 0.7
        }
    }

    // --------------------------------------------------------------- Window

    SlidePanel {
        id: win
        layerName: "control-center"
        shown: root.shown
        onDismissed: root.close()
        animateHeight: true
        implicitWidth: root.panelWidth
        implicitHeight: 800 // fixed: only the box inside changes size
        boxHeight: content.implicitHeight + 32

        Item {
            id: box
            anchors.fill: parent

            focus: true
            Keys.onPressed: event => {
                const home = root.page === "home";
                const wifi = root.page === "wifi";
                const bluetooth = root.page === "bluetooth";
                const audio = root.page === "sink" || root.page === "source";
                const name = home ? root.tiles[root.selected] : root.page;
                const node = root.nodeFor(home ? "sink" : root.page);
                const step = d => root.setVolume(node, root.volumeOf(node) + d * root.volumeStep);
                const back = !home && root.selected === -1;
                const onOff = !home && root.selected === -2;
                switch (event.key) {
                case Qt.Key_Escape:
                case Qt.Key_Backspace:
                    home ? root.close() : root.go("home");
                    break;
                case Qt.Key_Up:
                    if (onOff) break;
                    if (!home) root.move(-1);
                    else root.moveTile(-1, 0);
                    break;
                case Qt.Key_Down:
                    if (back || onOff) { if (root.rowCount > 0) root.selected = 0; }
                    else if (!home) root.move(1);
                    else root.moveTile(1, 0);
                    break;
                case Qt.Key_Left:
                    if (onOff) root.selected = -1;
                    else if (name === "player") root.previousTrack();
                    else if (home) root.moveTile(0, -1);
                    else if (audio && !back) step(-1);
                    else root.go("home");
                    break;
                case Qt.Key_Right:
                    if (onOff) break;
                    if (back) { if (wifi || bluetooth || audio) root.selected = -2; }
                    else if (name === "player") root.nextTrack();
                    else if (home) root.moveTile(0, 1);
                    else if (audio) step(1);
                    break;
                case Qt.Key_Plus:
                    if (home || audio) step(1);
                    break;
                case Qt.Key_Minus:
                    if (home || audio) step(-1);
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    if (event.isAutoRepeat) break;
                    if (home) root.go(name);
                    else if (onOff) root.switchPage();
                    else if (back) root.go("home");
                    else if (root.page === "power") root.choosePower(root.powerActions[root.selected]);
                    else if (wifi) root.chooseNetwork(root.networks[root.selected]);
                    else if (bluetooth) root.chooseBluetooth(root.btRows[root.selected]);
                    else root.chooseDevice(root.devicesOf(root.page)[root.selected]);
                    break;
                case Qt.Key_M:
                    if (home || audio) root.toggleMute(root.nodeFor(name === "source" ? "source" : "sink"));
                    break;
                default:
                    return;
                }
                event.accepted = true;
            }

            Column {
                id: content
                x: 16; y: 16
                width: parent.width - 32
                spacing: 8

                // Home
                Column {
                    visible: root.page === "home"
                    width: parent.width
                    spacing: 8

                    Column {
                        width: parent.width
                        bottomPadding: 8
                        Label {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: Qt.formatDateTime(clock.date, "HH:mm")
                            color: Style.primary
                            font.pixelSize: 56
                            font.weight: Font.DemiBold
                        }
                        Label {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: clock.date.toLocaleDateString(Qt.locale("en_US"), "dddd, MMMM d")
                            font.pixelSize: 18
                        }
                        Row {
                            id: battery
                            readonly property var device: UPower.displayDevice
                            readonly property var info: root.batteryStatus(device.percentage, device.state, UPower.onBattery,
                                device.state === UPowerDeviceState.Charging ? device.timeToFull : device.timeToEmpty)
                            readonly property color ink: info.low ? Style.error : Style.on_surface

                            visible: device.ready && device.isPresent
                            anchors.horizontalCenter: parent.horizontalCenter
                            topPadding: 6
                            spacing: 6
                            Icon {
                                text: String.fromCodePoint(battery.info.icon)
                                color: battery.info.low ? Style.error : Style.primary
                                font.pixelSize: 18
                            }
                            Label { text: battery.info.text; color: battery.ink }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 8
                        Tile {
                            width: (parent.width - 8) / 2
                            name: "power"
                            title: "Power"
                            status: "Lock, shut down"
                            on: true
                        }
                        Tile {
                            width: (parent.width - 8) / 2
                            name: "notifications"
                            title: "Notifications"
                            on: !root.notifications.dnd
                            status: (root.notifications.dnd ? "Do not disturb  ·  " : "") + (root.notifications.notes.length || "None")
                        }
                    }
                    Row {
                        width: parent.width
                        spacing: 8
                        Tile {
                            width: (parent.width - 8) / 2
                            name: "wifi"
                            title: "Wi-Fi"
                            on: Networking.wifiEnabled
                            status: !root.wifi ? "No adapter"
                                : !Networking.wifiEnabled ? "Off"
                                : root.wifiCurrent ? root.wifiCurrent.name
                                : root.wifiBusy ? "Connecting…" : "Not connected"
                        }
                        Tile {
                            width: (parent.width - 8) / 2
                            name: "bluetooth"
                            title: "Bluetooth"
                            on: root.btOn
                            status: !root.bt ? "No adapter"
                                : !root.btOn ? "Off"
                                : root.btPending ? "Connecting…"
                                : root.btConnected.length > 1 ? root.btConnected.length + " devices"
                                : root.btConnected.length ? root.btConnected[0].name : "On"
                        }
                    }
                    Row {
                        width: parent.width
                        spacing: 8
                        Tile {
                            width: (parent.width - 8) / 2
                            name: "night"
                            title: "Night light"
                            on: root.nightOn
                            status: root.nightOn ? "On" : "Off"
                        }
                        Tile {
                            width: (parent.width - 8) / 2
                            name: "updates"
                            image: Quickshell.shellPath("control-center/package.svg") // same as the status bar
                            title: "Updates"
                            on: root.updateCount > 0
                            status: root.updateCount < 0 ? "Checking…"
                                : root.updateCount === 0 ? "No update found"
                                : root.updateCount + " available"
                        }
                    }
                    Row {
                        width: parent.width
                        spacing: 8
                        Tile {
                            width: (parent.width - 8) / 2
                            name: "sink"
                            title: "Output"
                            on: !root.isMuted(root.sinkNode)
                            status: root.currentDevice("sink")
                        }
                        Tile {
                            width: (parent.width - 8) / 2
                            name: "source"
                            title: "Microphone"
                            on: !root.isMuted(root.sourceNode)
                            status: root.currentDevice("source")
                        }
                    }
                    VolumeSlider { kind: "sink" }
                    Player {}
                }

                // Wi-Fi
                Column {
                    visible: root.page === "wifi"
                    width: parent.width
                    spacing: 8

                    Header {
                        title: "WI-FI"
                        action: Networking.wifiEnabled ? "On" : "Off"
                    }
                    ListView {
                        id: wifiList
                        width: parent.width
                        height: Math.min(count, root.maxWifiRows) * root.rowHeight
                        visible: count > 0
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.networks
                        currentIndex: root.page === "wifi" ? root.selected : -1
                        highlightMoveDuration: 0

                        delegate: Row_ {
                            id: netRow
                            required property var modelData
                            readonly property bool active: !!modelData && modelData.connected
                            width: wifiList.width
                            text: modelData ? modelData.name : ""
                            current: active
                            onClicked: root.chooseNetwork(modelData)

                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: text !== ""
                                font.pixelSize: 13
                                color: Style.primary
                                text: !netRow.modelData ? ""
                                    : netRow.modelData.state === ConnectionState.Connecting ? "Connecting…"
                                    : netRow.active && root.selected === netRow.index ? "Disconnect" : ""
                                Click {
                                    enabled: netRow.active
                                    anchors.margins: -8
                                    onClicked: netRow.modelData.disconnect()
                                }
                            }
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !!netRow.modelData && !netRow.modelData.known && !root.isOpen(netRow.modelData)
                                name: "lock"
                                font.pixelSize: 14
                            }
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "bars" + root.bars(netRow.modelData)
                                font.pixelSize: 18
                            }
                        }
                    }
                    Label {
                        visible: root.networks.length === 0
                        leftPadding: 10
                        opacity: 0.7
                        text: !root.wifi ? "No Wi-Fi adapter"
                            : Networking.wifiEnabled ? "Searching…" : "Wi-Fi is off"
                    }

                    // Password of a new network
                    Rectangle {
                        visible: root.passwordFor !== null
                        width: parent.width
                        height: 64
                        color: Style.field
                        border.color: Style.outline
                        border.width: 1
                        onVisibleChanged: {
                            password.clear();
                            password.reveal = false;
                            if (visible)
                                password.forceActiveFocus();
                            else
                                box.forceActiveFocus();
                        }

                        Label {
                            x: 10; y: 8
                            width: parent.width - 20
                            elide: Text.ElideRight
                            font.pixelSize: 13
                            opacity: 0.75
                            text: root.passwordFor ? "Password for " + root.passwordFor.name : ""
                        }
                        TextInput {
                            id: password
                            property bool reveal: false
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.right: reveal_.left
                            anchors.rightMargin: 10
                            y: 32
                            clip: true
                            color: Style.on_surface
                            selectionColor: Style.primary
                            selectedTextColor: Style.on_primary
                            font.family: Style.fontFamily
                            font.pixelSize: 16
                            echoMode: reveal ? TextInput.Normal : TextInput.Password
                            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                            onAccepted: root.submitPassword(text)
                            Keys.onEscapePressed: root.cancelPassword()
                        }
                        Label {
                            id: reveal_
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            y: 33
                            font.pixelSize: 13
                            color: Style.primary
                            text: password.reveal ? "Hide" : "Show"
                            Click { anchors.margins: -6; onClicked: password.reveal = !password.reveal }
                        }
                    }
                }

                // Bluetooth
                Column {
                    visible: root.page === "bluetooth"
                    width: parent.width
                    spacing: 8

                    Header {
                        title: "BLUETOOTH"
                        action: root.btOn ? "On" : "Off"
                    }
                    ListView {
                        id: btList
                        width: parent.width
                        height: Math.min(count, root.maxWifiRows) * root.rowHeight
                        visible: count > 0
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.btRows
                        currentIndex: root.page === "bluetooth" ? root.selected : -1
                        highlightMoveDuration: 0

                        delegate: Row_ {
                            id: btRow
                            required property var modelData
                            readonly property bool search: modelData === "search"
                            readonly property var device: search ? null : modelData
                            width: btList.width
                            text: search ? (root.btSearching ? "Stop searching" : "Pair new device") : device ? device.name : ""
                            current: !!device && device.connected
                            onClicked: root.chooseBluetooth(modelData)

                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: text !== ""
                                font.pixelSize: 13
                                color: Style.primary
                                text: btRow.search ? (root.btSearching ? "Searching…" : "")
                                    : !btRow.device ? ""
                                    : btRow.device.pairing ? "Pairing…"
                                    : btRow.device.state === BluetoothDeviceState.Connecting ? "Connecting…"
                                    : btRow.device.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                                    : root.selected !== btRow.index ? ""
                                    : btRow.device.connected ? "Disconnect"
                                    : btRow.device.paired ? "Connect" : "Pair"
                            }
                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !!btRow.device && btRow.device.connected && btRow.device.batteryAvailable
                                font.pixelSize: 13
                                text: visible ? Math.round(btRow.device.battery * 100) + " %" : ""
                            }
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: btRow.search && !root.btSearching
                                name: "plus"
                                font.pixelSize: 18
                            }
                        }
                    }
                    Label {
                        visible: !root.btOn
                        leftPadding: 10
                        opacity: 0.7
                        text: root.bt ? "Bluetooth is off" : "No Bluetooth adapter"
                    }
                }

                AudioPage { kind: "sink"; title: "OUTPUT" }
                AudioPage { kind: "source"; title: "MICROPHONE" }

                // Power
                Column {
                    id: powerPage
                    visible: root.page === "power"
                    width: parent.width
                    spacing: 8

                    Header { title: "POWER" }
                    Column {
                        width: parent.width
                        Repeater {
                            model: root.powerActions
                            Rectangle {
                                id: powerRow
                                required property var modelData
                                required property int index
                                readonly property bool armed: root.armed === modelData.id
                                width: powerPage.width
                                height: 48
                                color: armed ? Qt.alpha(Style.error, 0.25)
                                    : root.selected === index ? Style.selection : "transparent"
                                Icon {
                                    x: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: powerRow.modelData.id
                                    font.pixelSize: 22
                                    color: powerRow.armed ? Style.error : Style.primary
                                }
                                Label {
                                    x: 48
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: powerRow.modelData.text
                                    font.weight: Font.DemiBold
                                }
                                Label {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: powerRow.armed
                                    text: "Again to confirm"
                                    color: Style.error
                                    font.pixelSize: 13
                                }
                                Click {
                                    hoverEnabled: true
                                    onPositionChanged: root.selected = powerRow.index
                                    onClicked: {
                                        root.selected = powerRow.index;
                                        root.choosePower(powerRow.modelData);
                                    }
                                }
                            }
                        }
                    }
                }

                Label {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: root.error
                    color: Style.error
                    font.pixelSize: 13
                    leftPadding: 10
                }
            }
        }
    }
}
