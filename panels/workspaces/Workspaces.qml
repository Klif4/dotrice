// View of the workspaces (SUPER + TAB), windows shown live, in two levels:
//   1. the current workspace, on the active screen: all its windows, even those off the screen
//   2. all the workspaces, one panel per screen: TAB again with SUPER still held
//   quickshell -p ~/.config/hypr-custom-rice/panels ipc call workspaces toggle   (open level 1 / close)
//   quickshell -p ~/.config/hypr-custom-rice/panels ipc call workspaces next     (go to the other level)
//
// "zoom" goes from 0 (level 1) to 1 (level 2): sizes and places all follow it.
//
// Nothing about the screens is written here. Hyprland says where each workspace
// is; for those not created yet, its rules do (place_workspaces in hyprland/screens/screens.lua).
//
// Keys:  arrows = move (from one screen to the other too), Enter = go there,
//        1 to 9 = go to this workspace directly, Esc = close,
//        Delete (level 1) = close the selected window
// Mouse: click = go there, on a window = focus it,
//        drag a window (level 2) = move it to another workspace of the same panel

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "../shared"

Scope {
    id: root

    // @config Panels: Workspaces view
    // Settings
    readonly property int columns: 4
    readonly property int tileWidth: 372 // preview and its margins
    readonly property int margin: 8
    readonly property int labelHeight: 24
    readonly property int cardHeight: 420 // windows of the current workspace: smaller if there are many
    readonly property int zoomMs: 280 // from one level to the other
    readonly property int closeFadeMs: 120 // closed window: fades out, then the others take its place
    readonly property int glideMs: 200

    property bool shown: false
    property bool opening: false
    property bool all: false // level 2
    property bool openAll: false // TAB pressed twice before the view was there
    property string current: "" // workspace of level 1
    property string selectedWindow: "" // address, in level 1
    readonly property int fullWidth: columns * tileWidth
    readonly property var cards: layout(state, current)
    property real zoom: all ? 1 : 0
    Behavior on zoom {
        enabled: root.shown
        NumberAnimation { duration: root.zoomMs; easing.type: Easing.OutCubic }
    }
    property string mainScreen: "" // has the keyboard
    property var state: ({ rules: [], workspaces: [], clients: [], monitors: [] })
    property string selected: "" // workspace name
    readonly property var places: placement(state)
    readonly property var order: [].concat(...places.map(p => p.names))

    // [{ monitor, names }], from the left screen to the right one
    function placement(s) {
        const monitors = s.monitors.filter(m => !m.disabled).sort((a, b) => a.x - b.x || a.y - b.y);
        const known = name => monitors.some(m => m.name === name);
        const where = new Map();
        // The last rule wins; rules of an unplugged screen go to the first one
        for (const r of s.rules) {
            if (/^\d+$/.test(r.workspaceString) && r.monitor && monitors.length > 0)
                where.set(r.workspaceString, known(r.monitor) ? r.monitor : monitors[0].name);
        }
        for (const w of s.workspaces) {
            if (known(w.monitor) && (w.id > 0 || w.windows > 0))
                where.set(w.name, w.monitor);
        }
        const special = n => n.startsWith("special:");
        return monitors.map(m => ({
            monitor: m,
            names: [...where.keys()].filter(n => where.get(n) === m.name)
                .sort((a, b) => special(a) - special(b) || a.localeCompare(b, "en", { numeric: true }))
        }));
    }
    function clientsOf(name) {
        return state.clients.filter(c => c.mapped && c.workspace.name === name)
            .sort((a, b) => a.focusHistoryID - b.focusHistoryID); // last used first
    }
    function isActive(name) {
        return state.monitors.some(m => m.activeWorkspace.name === name || m.specialWorkspace.name === name);
    }

    // Level 1: windows from left to right, in centered rows, as large as they can be
    // { width, height, rows: [[address]], places: { address: { x, y, w, h } } }
    function layout(s, name) {
        const monitor = s.monitors.find(m => m.name === mainScreen);
        const list = s.clients.filter(c => c.mapped && c.workspace.name === name)
            .sort((a, b) => a.floating - b.floating || a.at[0] - b.at[0] || a.at[1] - b.at[1]);
        const result = { width: 0, height: 0, rows: [], places: {} };
        if (!monitor || list.length === 0)
            return result;
        const maxHeight = monitor.height / monitor.scale * 0.66;
        let rows, rowHeight;
        for (let h = cardHeight; ; h -= 10) {
            rows = [];
            rowHeight = h + 2 * margin + labelHeight;
            let used = Infinity;
            for (const c of list) {
                const ratio = c.size[0] / Math.max(1, c.size[1]);
                const w = Math.round(Math.min(ratio * h, fullWidth - 2 * margin));
                const cell = { address: c.address, w: w, h: Math.round(w / ratio), space: (h - w / ratio) / 2 };
                if (used + w + 2 * margin > fullWidth) {
                    rows.push([]);
                    used = 0;
                }
                rows[rows.length - 1].push(cell);
                used += w + 2 * margin;
            }
            if (rows.length * rowHeight <= maxHeight || h <= 100)
                break;
        }
        rows.forEach((row, i) => {
            const width = row.reduce((sum, c) => sum + c.w + 2 * margin, 0);
            let x = Math.round((fullWidth - width) / 2);
            for (const c of row) {
                result.places[c.address] = { x: x + margin, y: Math.round(i * rowHeight + margin + c.space), w: c.w, h: c.h };
                x += c.w + 2 * margin;
            }
            result.width = Math.max(result.width, width);
        });
        result.height = rows.length * rowHeight;
        result.rows = rows.map(row => row.map(c => c.address));
        return result;
    }

    // The window may ask for a confirmation: it only leaves the view once really closed
    function closeWindow(address) {
        if (address)
            Hyprland.dispatch(`hl.dsp.window.close({ window = 'address:${address}' })`);
    }
    property var closed: [] // addresses fading out
    property bool gliding: false
    property real room: 0 // largest height of level 1 since the opening: its window does not shrink
    onCardsChanged: room = Math.max(room, cards.height)
    Timer { id: fading; interval: root.closeFadeMs; onTriggered: root.refresh() }
    Timer { id: glideEnd; interval: root.glideMs + 50; onTriggered: root.gliding = false }

    function open() {
        openAll = false;
        closed = [];
        opening = true;
        snapshotVersion++;
        refresh();
    }
    function close() {
        opening = false;
        shown = false;
    }
    function next() {
        if (opening)
            openAll = !openAll;
        else if (!shown)
            open();
        else
            all = !all || cards.rows.length === 0;
    }
    function refresh() { reader.running = true; }
    function show_() {
        opening = false;
        const focused = state.monitors.find(m => m.focused) ?? state.monitors[0];
        if (!focused)
            return;
        mainScreen = focused.name;
        selected = focused.activeWorkspace.name;
        current = focused.specialWorkspace.name || selected;
        selectedWindow = clientsOf(current)[0]?.address ?? "";
        room = cards.height;
        all = openAll || cards.rows.length === 0; // nothing to show in level 1
        shown = true;
    }
    function moveCard(delta) {
        const list = [].concat(...cards.rows);
        const i = list.indexOf(selectedWindow) + delta;
        if (i >= 0 && i < list.length)
            selectedWindow = list[i];
    }
    function moveCardRow(delta) { // to the closest one in the other row
        const from = cards.places[selectedWindow];
        const row = cards.rows[cards.rows.findIndex(r => r.includes(selectedWindow)) + delta];
        if (!from || !row)
            return;
        const distance = a => Math.abs(cards.places[a].x + cards.places[a].w / 2 - from.x - from.w / 2);
        selectedWindow = row.reduce((a, b) => distance(b) < distance(a) ? b : a);
    }
    function move(delta) {
        const i = order.indexOf(selected) + delta;
        if (i >= 0 && i < order.length)
            selected = order[i];
    }
    function moveRow(rows) { // stays on the same screen
        const names = places.find(p => p.names.includes(selected))?.names ?? [];
        const i = names.indexOf(selected) + rows * columns;
        if (i >= 0 && i < names.length)
            selected = names[i];
    }
    // Workspace names come from Hyprland: quotes are escaped for its Lua
    function lua(s) { return "'" + s.replace(/\\/g, "\\\\").replace(/'/g, "\\'") + "'"; }
    function target(name) { return /^\d+$/.test(name) || name.startsWith("special:") ? name : "name:" + name; }
    function go(name) {
        if (!name)
            return;
        close();
        if (name.startsWith("special:"))
            Hyprland.dispatch(`hl.dsp.workspace.toggle_special(${lua(name.slice(8))})`);
        else
            Hyprland.dispatch(`hl.dsp.focus({ workspace = ${lua(target(name))} })`);
    }
    function focusWindow(address) {
        close();
        Hyprland.dispatch(`hl.dsp.focus({ window = 'address:${address}' })`);
    }
    function moveWindow(address, name) {
        Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${lua(target(name))}, follow = false, window = 'address:${address}' })`);
        later.restart();
    }

    Process {
        id: reader
        command: [Quickshell.shellPath("workspaces/workspaces.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                const before = [].concat(...root.cards.rows).indexOf(root.selectedWindow);
                let state;
                try { state = JSON.parse(text); } catch (e) { return; }
                if (root.shown && state.clients.length < root.state.clients.length) {
                    root.gliding = true;
                    glideEnd.restart();
                }
                root.state = state;
                const list = [].concat(...root.cards.rows);
                if (root.shown && !list.includes(root.selectedWindow)) // closed: its neighbour
                    root.selectedWindow = list[Math.max(0, Math.min(before, list.length - 1))] ?? "";
                if (root.opening)
                    root.show_();
                else if (root.shown && root.cards.rows.length === 0)
                    root.all = true; // last window closed
            }
        }
    }
    // Windows and workspaces changing while the view is open
    Connections {
        target: Hyprland
        enabled: root.shown
        function onRawEvent(event) {
            if (event.name === "closewindow") {
                root.closed = root.closed.concat("0x" + event.data);
                fading.restart();
            }
            later.start();
        }
    }
    Timer { id: later; interval: 60; onTriggered: if (!fading.running) root.refresh() }

    // Last image of each window, for those off the screen (see snapshots.sh): taken when the
    // focus leaves a window, while it is still sliding away, and once the new one is in place
    readonly property string snapshots: Quickshell.env("XDG_RUNTIME_DIR") + "/workspaces-panel/"
    property int snapshotVersion: 0 // read again at each opening
    property string lastFocused: ""
    function snapshot(address) {
        if (address)
            Quickshell.execDetached([Quickshell.shellPath("workspaces/snapshots.sh"), address]);
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "activewindowv2" || !event.data)
                return;
            const address = "0x" + event.data;
            if (address === root.lastFocused)
                return;
            root.snapshot(root.lastFocused);
            root.lastFocused = address;
            inPlace.restart();
        }
    }
    Timer { id: inPlace; interval: 600; onTriggered: root.snapshot(root.lastFocused) }

    IpcHandler {
        target: "workspaces"
        function toggle(): void { root.shown || root.opening ? root.close() : root.open(); }
        function next(): void { root.next(); }
        function close(): void { root.close(); }
    }

    // The windows left take the place of a closed one
    component Glide: NumberAnimation {
        duration: root.gliding ? root.glideMs : 0
        easing.type: Easing.OutCubic
    }

    Variants {
        id: panels
        model: Quickshell.screens

        SlidePanel {
            id: win
            required property var modelData
            readonly property var place: root.places.find(p => p.monitor.name === modelData.name) ?? null
            readonly property bool main: root.mainScreen === modelData.name
            readonly property real zoom: main ? root.zoom : 1 // the other screens only have level 2
            readonly property int previewWidth: root.tileWidth - 2 * root.margin
            readonly property int previewHeight: Math.round(previewWidth * modelData.height / modelData.width)
            readonly property int tileHeight: previewHeight + 2 * root.margin + root.labelHeight
            readonly property int top: header.height + 10
            function mix(a, b) { return a + (b - a) * zoom; }
            property real cardsWidth: Math.max(root.cards.width, 240)
            property real cardsHeight: root.cards.height
            Behavior on cardsWidth { Glide {} }
            Behavior on cardsHeight { Glide {} }

            screen: modelData
            layerName: "workspaces-panel"
            shown: root.shown && (root.all || main) && place !== null && place.names.length > 0
            takesKeyboard: main
            grabWindows: panels.instances // a click in the other panel is not outside
            onDismissed: root.close()
            onShownChanged: if (shown && main) keys.forceActiveFocus()
            centered: true
            // The window has its final size from the start, only the box inside grows: smoother
            implicitWidth: root.fullWidth + 32
            implicitHeight: Math.max(grid.height, main ? root.room : 0) + top + 32 + Style.gap
            boxWidth: mix(cardsWidth, root.fullWidth) + 32
            boxHeight: mix(cardsHeight, grid.height) + top + 32

            Item {
                id: keys
                anchors.fill: parent
                focus: true
                Keys.onPressed: event => {
                    // Digits, and the same keys without Shift on a French keyboard
                    const french = [Qt.Key_Ampersand, Qt.Key_Eacute, Qt.Key_QuoteDbl, Qt.Key_Apostrophe,
                        Qt.Key_ParenLeft, Qt.Key_Minus, Qt.Key_Egrave, Qt.Key_Underscore, Qt.Key_Ccedilla];
                    // Accented keys may come in their lower case form
                    const typed = ["&", "é", "\"", "'", "(", "-", "è", "_", "ç"].indexOf(event.text);
                    const digit = event.key >= Qt.Key_1 && event.key <= Qt.Key_9 ? event.key - Qt.Key_0
                        : 1 + (typed >= 0 ? typed : french.indexOf(event.key));
                    switch (event.key) {
                    case Qt.Key_Left: root.all ? root.move(-1) : root.moveCard(-1); break;
                    case Qt.Key_Right: root.all ? root.move(1) : root.moveCard(1); break;
                    case Qt.Key_Up: root.all ? root.moveRow(-1) : root.moveCardRow(-1); break;
                    case Qt.Key_Down: root.all ? root.moveRow(1) : root.moveCardRow(1); break;
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                        if (event.isAutoRepeat)
                            break;
                        if (root.all)
                            root.go(root.selected);
                        else if (root.cards.places[root.selectedWindow])
                            root.focusWindow(root.selectedWindow);
                        break;
                    case Qt.Key_Delete:
                        if (!root.all && !event.isAutoRepeat)
                            root.closeWindow(root.selectedWindow);
                        break;
                    case Qt.Key_Escape: root.close(); break;
                    default:
                        if (digit < 1 || !root.order.includes(String(digit)))
                            return;
                        root.go(String(digit));
                    }
                    event.accepted = true;
                }

                Item {
                    id: content
                    x: Math.round((parent.width - width) / 2) // does not move while the box grows
                    y: 16
                    width: root.fullWidth

                    Label {
                        id: header
                        x: (content.width - win.boxWidth + 32) / 2 + root.margin
                        text: "WORKSPACES"
                        opacity: win.zoom
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.5
                    }
                    Label {
                        x: header.x
                        text: root.current.startsWith("special:") ? "SPECIAL WORKSPACE" : "WORKSPACE " + root.current
                        opacity: 1 - win.zoom
                        font: header.font
                    }

                    // Level 1: selection and titles, the windows themselves are below
                    Repeater {
                        model: ScriptModel { values: win.main ? [].concat(...root.cards.rows) : [] }
                        delegate: Rectangle {
                            id: card
                            required property string modelData // window address
                            readonly property var place: root.cards.places[modelData] ?? { x: 0, y: 0, w: 0, h: 0 }
                            readonly property var client: root.state.clients.find(c => c.address === modelData) ?? null
                            x: place.x - root.margin
                            y: win.top + place.y - root.margin
                            width: place.w + 2 * root.margin
                            height: place.h + 2 * root.margin + root.labelHeight
                            Behavior on x { Glide {} }
                            Behavior on y { Glide {} }
                            Behavior on width { Glide {} }
                            Behavior on height { Glide {} }
                            opacity: root.closed.includes(modelData) ? 0 : Math.max(0, 1 - 2 * win.zoom)
                            visible: opacity > 0
                            color: root.selectedWindow === modelData ? Style.selection : "transparent"
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.all
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: root.selectedWindow = card.modelData
                                onClicked: root.focusWindow(card.modelData)
                            }
                            Label {
                                x: root.margin + 2
                                y: root.margin + card.place.h + 6
                                width: parent.width - 2 * x
                                text: card.client?.title || card.client?.class || ""
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                font.pixelSize: 13
                            }
                        }
                    }

                    // Level 2: one tile per workspace
                    Grid {
                        id: grid
                        y: win.top
                        columns: root.columns
                        opacity: win.zoom
                        Repeater {
                            model: ScriptModel { values: win.place?.names ?? [] }

                            delegate: Rectangle {
                                id: tile
                                required property string modelData // workspace name
                                readonly property var windows: root.clientsOf(modelData)
                                readonly property bool active: root.isActive(modelData)
                                readonly property bool special: modelData.startsWith("special:")
                                width: root.tileWidth
                                height: win.tileHeight
                                color: root.selected === modelData ? Style.selection : "transparent"

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: root.all
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPositionChanged: root.selected = tile.modelData
                                    onClicked: root.go(tile.modelData)
                                }

                                Rectangle {
                                    id: preview
                                    x: root.margin; y: root.margin
                                    width: win.previewWidth
                                    height: win.previewHeight
                                    color: Style.field

                                    Label {
                                        anchors.centerIn: parent
                                        visible: tile.windows.length === 0
                                        text: tile.special ? "" : tile.modelData
                                        font.pixelSize: 48
                                        font.weight: Font.DemiBold
                                        opacity: 0.25
                                    }
                                }

                                Rectangle { // current one
                                    id: dot
                                    visible: tile.active
                                    x: root.margin + 2
                                    anchors.verticalCenter: name.verticalCenter
                                    width: 8; height: 8; radius: 4
                                    color: Style.primary
                                }
                                Label {
                                    id: name
                                    x: root.margin + (tile.active ? 18 : 2)
                                    y: preview.y + preview.height + 6
                                    width: parent.width - x - root.margin
                                    text: {
                                        const first = tile.windows[0], more = tile.windows.length - 1;
                                        const n = tile.special ? "Special" : tile.modelData;
                                        return first ? n + "  ·  " + (first.title || first.class) + (more > 0 ? "  +" + more : "") : n;
                                    }
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    font.pixelSize: 13
                                    font.weight: tile.active ? Font.DemiBold : Font.Normal
                                }
                            }
                        }
                    }

                    // The windows, above both levels: they travel from their card to their tile
                    Item {
                        id: windows
                        y: win.top
                        Repeater {
                            model: ScriptModel {
                                values: root.state.clients
                                    .filter(c => c.mapped && win.place?.names.includes(c.workspace.name))
                                    .map(c => c.address).sort()
                            }
                            delegate: Item {
                                id: thumb
                                required property string modelData // window address
                                readonly property var client: root.state.clients.find(c => c.address === modelData) ?? null
                                readonly property string workspace: client?.workspace.name ?? ""
                                readonly property var mini: miniature()
                                readonly property bool offScreen: mini.cw <= 0 || mini.ch <= 0 // cannot be captured
                                readonly property var card: win.main ? root.cards.places[modelData] ?? null : null
                                property real cardX: card?.x ?? 0
                                property real cardY: card?.y ?? 0
                                property real cardW: card?.w ?? 0
                                property real cardH: card?.h ?? 0
                                Behavior on cardX { Glide {} }
                                Behavior on cardY { Glide {} }
                                Behavior on cardW { Glide {} }
                                Behavior on cardH { Glide {} }
                                property real fade: root.closed.includes(modelData) ? 0 : 1
                                Behavior on fade { NumberAnimation { duration: root.closeFadeMs } }
                                // Whole window in the card; in the tile, cut at the edges of the screen (cx, cy, cw, ch)
                                readonly property real homeX: card ? win.mix(cardX, mini.cx) : mini.cx
                                readonly property real homeY: card ? win.mix(cardY, mini.cy) : mini.cy
                                property bool sent: false // being moved: hidden until Hyprland has done it
                                onWorkspaceChanged: sent = false
                                x: homeX
                                y: homeY
                                width: card ? win.mix(cardW, mini.cw) : mini.cw
                                height: card ? win.mix(cardH, mini.ch) : mini.ch
                                clip: !mouse.drag.active
                                z: mouse.drag.active ? 1000 : client ? level(client) - client.focusHistoryID / 1000 : 0
                                // Maximized ones at the bottom: the windows behind them stay visible
                                function level(c) { return c.fullscreen ? 100 : c.pinned ? 400 : c.floating ? 300 : 200; }
                                opacity: fade * (sent ? 0 : mouse.drag.active ? 0.85 : card ? 1 : win.zoom)

                                function miniature() {
                                    const i = win.place?.names.indexOf(workspace) ?? -1;
                                    const m = root.state.monitors.find(m => m.id === client?.monitor);
                                    if (i < 0 || !m)
                                        return { x: 0, y: 0, w: 0, h: 0, cx: 0, cy: 0, cw: 0, ch: 0 };
                                    const left = (i % root.columns) * root.tileWidth + root.margin;
                                    const top = Math.floor(i / root.columns) * win.tileHeight + root.margin;
                                    const ratio = win.previewWidth / win.modelData.width;
                                    const x = left + (client.at[0] - m.x) * ratio, y = top + (client.at[1] - m.y) * ratio;
                                    const w = client.size[0] * ratio, h = client.size[1] * ratio;
                                    const inX = v => Math.max(left, Math.min(left + win.previewWidth, v));
                                    const inY = v => Math.max(top, Math.min(top + win.previewHeight, v));
                                    return { x: x, y: y, w: w, h: h, cx: inX(x), cy: inY(y),
                                        cw: inX(x + w) - inX(x), ch: inY(y + h) - inY(y) };
                                }
                                function home() {
                                    x = Qt.binding(() => homeX);
                                    y = Qt.binding(() => homeY);
                                }

                                Item { // the whole window
                                    id: whole
                                    x: thumb.card ? win.mix(0, thumb.mini.x - thumb.mini.cx) : thumb.mini.x - thumb.mini.cx
                                    y: thumb.card ? win.mix(0, thumb.mini.y - thumb.mini.cy) : thumb.mini.y - thumb.mini.cy
                                    width: thumb.card ? win.mix(thumb.cardW, thumb.mini.w) : thumb.mini.w
                                    height: thumb.card ? win.mix(thumb.cardH, thumb.mini.h) : thumb.mini.h

                                    Rectangle { anchors.fill: parent; color: Style.surface }
                                    ScreencopyView {
                                        id: capture
                                        anchors.fill: parent
                                        property bool restarting: false
                                        captureSource: win.visible && !thumb.offScreen && !restarting
                                            ? Hyprland.toplevels.values.find(t => "0x" + t.address === thumb.modelData)?.wayland ?? null : null
                                        live: thumb.opacity > 0
                                        layer.enabled: true // else see-through windows make a hole in the panel
                                        // Between the two levels the image keeps its size: not made again at each step
                                        layer.textureSize: thumb.card && win.zoom > 0 && win.zoom < 1
                                            ? Qt.size(thumb.card.w, thumb.card.h) : Qt.size(0, 0)
                                        layer.smooth: true
                                    }
                                    Timer { // the capture stops while the window changes size: started again
                                        interval: 250
                                        repeat: true
                                        running: win.visible && !thumb.offScreen && thumb.fade === 1 && !capture.hasContent
                                        onTriggered: { capture.restarting = true; capture.restarting = false; }
                                    }
                                    Image { // off the screen: last image seen
                                        id: last
                                        anchors.fill: parent
                                        visible: thumb.offScreen
                                        source: win.visible && thumb.offScreen && thumb.card
                                            ? "file://" + root.snapshots + thumb.modelData + ".jpg?" + root.snapshotVersion : ""
                                        asynchronous: true
                                        cache: false
                                        smooth: true
                                        mipmap: true
                                    }
                                    Image {
                                        // Never seen yet: large icon in the middle
                                        readonly property bool alone: thumb.offScreen && last.status === Image.Error
                                        readonly property int size: alone ? Math.min(72, parent.width / 2) : 28
                                        x: alone ? (parent.width - width) / 2 : 6
                                        y: alone ? (parent.height - height) / 2 : parent.height - height - 6
                                        width: size; height: size
                                        sourceSize: Qt.size(144, 144)
                                        visible: parent.width > 50 && parent.height > 50
                                        source: {
                                            const c = thumb.client?.class ?? "";
                                            return Quickshell.iconPath(DesktopEntries.heuristicLookup(c)?.icon || c.toLowerCase(), "application-x-executable");
                                        }
                                    }
                                    Rectangle {
                                        anchors.fill: parent
                                        color: "transparent"
                                        border.color: mouse.containsMouse ? Style.primary : Style.outline
                                        border.width: Style.outlineWidth
                                    }
                                }
                                MouseArea {
                                    id: mouse
                                    anchors.fill: parent
                                    enabled: root.all || thumb.card !== null
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    drag.target: root.all ? thumb : null
                                    drag.threshold: 8
                                    property bool dragged: false
                                    drag.onActiveChanged: if (drag.active) dragged = true
                                    onPressed: dragged = false
                                    onPositionChanged: {
                                        if (drag.active)
                                            return;
                                        if (root.all)
                                            root.selected = thumb.workspace;
                                        else
                                            root.selectedWindow = thumb.modelData;
                                    }
                                    onClicked: if (!dragged) root.focusWindow(thumb.modelData)
                                    onReleased: event => {
                                        if (!dragged)
                                            return;
                                        const p = mapToItem(grid, event.x, event.y);
                                        const over = grid.childAt(p.x, p.y);
                                        thumb.home();
                                        if (over && over.modelData !== undefined && over.modelData !== thumb.workspace) {
                                            thumb.sent = true;
                                            back.start();
                                            root.selected = over.modelData;
                                            root.moveWindow(thumb.modelData, over.modelData);
                                        }
                                    }
                                    onCanceled: thumb.home()
                                }
                                Timer { id: back; interval: 600; onTriggered: thumb.sent = false }
                            }
                        }
                    }
                }
            }
        }
    }
}
