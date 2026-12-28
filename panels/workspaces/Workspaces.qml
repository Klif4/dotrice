// View of the workspaces (SUPER + TAB): one panel per screen, windows shown live.
//   quickshell -p ~/.config/panels ipc call workspaces toggle
//
// Nothing about the screens is written here. Hyprland says where each workspace
// is; for those not created yet, its rules do (place_workspaces in custom.lua).
//
// Keys:  arrows = move (from one screen to the other too), Enter = go there,
//        1 to 9 = go there directly, Esc = close
// Mouse: click = go there, on a window = focus it,
//        drag a window = move it to another workspace of the same panel

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "../shared"

Scope {
    id: root

    // Settings
    readonly property int columns: 4
    readonly property int tileWidth: 372 // preview and its margins
    readonly property int margin: 8

    property bool shown: false
    property bool opening: false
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

    function open() {
        opening = true;
        refresh();
    }
    function close() {
        opening = false;
        shown = false;
    }
    function refresh() { reader.running = true; }
    function show_() {
        opening = false;
        const focused = state.monitors.find(m => m.focused) ?? state.monitors[0];
        if (!focused)
            return;
        mainScreen = focused.name;
        selected = focused.activeWorkspace.name;
        shown = true;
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
                try { root.state = JSON.parse(text); } catch (e) { return; }
                if (root.opening)
                    root.show_();
            }
        }
    }
    // Windows and workspaces changing while the view is open
    Connections {
        target: Hyprland
        enabled: root.shown
        function onRawEvent(event) { later.start(); }
    }
    Timer { id: later; interval: 60; onTriggered: root.refresh() }

    IpcHandler {
        target: "workspaces"
        function toggle(): void { root.shown || root.opening ? root.close() : root.open(); }
        function close(): void { root.close(); }
    }

    Variants {
        id: panels
        model: Quickshell.screens

        SlidePanel {
            id: win
            required property var modelData
            readonly property var place: root.places.find(p => p.monitor.name === modelData.name) ?? null
            readonly property bool main: root.mainScreen === modelData.name

            screen: modelData
            layerName: "workspaces-panel"
            shown: root.shown && place !== null && place.names.length > 0
            takesKeyboard: main
            grabWindows: panels.instances // a click in the other panel is not outside
            onDismissed: root.close()
            onShownChanged: if (shown && main) keys.forceActiveFocus()
            centered: true
            implicitWidth: root.columns * root.tileWidth + 32
            implicitHeight: win.boxHeight + Style.gap
            boxHeight: content.implicitHeight + 32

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
                    case Qt.Key_Left: root.move(-1); break;
                    case Qt.Key_Right: root.move(1); break;
                    case Qt.Key_Up: root.moveRow(-1); break;
                    case Qt.Key_Down: root.moveRow(1); break;
                    case Qt.Key_Return:
                    case Qt.Key_Enter: if (!event.isAutoRepeat) root.go(root.selected); break;
                    case Qt.Key_Escape: root.close(); break;
                    default:
                        if (digit < 1 || !root.order.includes(String(digit)))
                            return;
                        root.go(String(digit));
                    }
                    event.accepted = true;
                }

                Column {
                    id: content
                    x: 16; y: 16
                    width: parent.width - 32
                    spacing: 10

                    Label {
                        text: "WORKSPACES"
                        leftPadding: root.margin
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.5
                    }

                    Grid {
                        id: grid
                        columns: root.columns
                        Repeater {
                            model: ScriptModel { values: win.place?.names ?? [] }

                            delegate: Rectangle {
                                id: tile
                                required property string modelData // workspace name
                                readonly property var windows: root.clientsOf(modelData)
                                readonly property bool active: root.isActive(modelData)
                                readonly property bool special: modelData.startsWith("special:")
                                readonly property real ratio: preview.width / win.modelData.width
                                width: root.tileWidth
                                height: preview.height + 2 * root.margin + 24
                                z: drag.window ? 1 : 0 // the dragged window passes over the others
                                color: root.selected === modelData ? Style.selection : "transparent"

                                QtObject { id: drag; property var window: null }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPositionChanged: root.selected = tile.modelData
                                    onClicked: root.go(tile.modelData)
                                }

                                Rectangle {
                                    id: preview
                                    x: root.margin; y: root.margin
                                    width: parent.width - 2 * root.margin
                                    height: Math.round(width * win.modelData.height / win.modelData.width)
                                    color: Style.field
                                    clip: drag.window === null

                                    Label {
                                        anchors.centerIn: parent
                                        visible: tile.windows.length === 0
                                        text: tile.special ? "" : tile.modelData
                                        font.pixelSize: 48
                                        font.weight: Font.DemiBold
                                        opacity: 0.25
                                    }

                                    Repeater {
                                        model: ScriptModel {
                                            values: tile.windows.map(c => c.address).sort()
                                        }
                                        delegate: Item {
                                            id: thumb
                                            required property string modelData // window address
                                            readonly property var client: tile.windows.find(c => c.address === modelData) ?? null
                                            readonly property var monitor: root.state.monitors.find(m => m.id === client?.monitor) ?? null
                                            readonly property real homeX: client && monitor ? (client.at[0] - monitor.x) * tile.ratio : 0
                                            readonly property real homeY: client && monitor ? (client.at[1] - monitor.y) * tile.ratio : 0
                                            property bool sent: false // being moved: hidden until Hyprland has done it
                                            x: homeX
                                            y: homeY
                                            width: client ? client.size[0] * tile.ratio : 0
                                            height: client ? client.size[1] * tile.ratio : 0
                                            z: mouse.drag.active ? 1000 : client ? level(client) - client.focusHistoryID / 1000 : 0
                                            // Maximized ones at the bottom: the windows behind them stay visible
                                            function level(c) { return c.fullscreen ? 100 : c.pinned ? 400 : c.floating ? 300 : 200; }
                                            opacity: sent ? 0 : mouse.drag.active ? 0.85 : 1

                                            function home() {
                                                x = Qt.binding(() => homeX);
                                                y = Qt.binding(() => homeY);
                                            }

                                            Rectangle { anchors.fill: parent; color: Style.surface }
                                            ScreencopyView {
                                                anchors.fill: parent
                                                captureSource: win.visible
                                                    ? Hyprland.toplevels.values.find(t => "0x" + t.address === thumb.modelData)?.wayland ?? null : null
                                                live: true
                                                layer.enabled: true // else see-through windows make a hole in the panel
                                            }
                                            Image {
                                                x: 6
                                                y: parent.height - height - 6
                                                width: 28; height: 28
                                                sourceSize: Qt.size(56, 56)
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
                                            MouseArea {
                                                id: mouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                drag.target: thumb
                                                drag.threshold: 8
                                                onPositionChanged: if (!drag.active) root.selected = tile.modelData
                                                drag.onActiveChanged: if (drag.active) tile.startDrag(thumb.modelData)
                                                onClicked: root.focusWindow(thumb.modelData)
                                                onReleased: event => {
                                                    if (!tile.dragging())
                                                        return;
                                                    const p = mapToItem(grid, event.x, event.y);
                                                    const over = grid.childAt(p.x, p.y);
                                                    tile.startDrag(null);
                                                    thumb.home();
                                                    if (over && over.modelData !== undefined && over.modelData !== tile.modelData) {
                                                        thumb.sent = true;
                                                        back.start();
                                                        root.selected = over.modelData;
                                                        root.moveWindow(thumb.modelData, over.modelData);
                                                    }
                                                }
                                                onCanceled: { tile.startDrag(null); thumb.home(); }
                                            }
                                            Timer { id: back; interval: 600; onTriggered: thumb.sent = false }
                                        }
                                    }
                                }
                                function startDrag(address) { drag.window = address; }
                                function dragging() { return drag.window !== null; }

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
                }
            }
        }
    }
}
