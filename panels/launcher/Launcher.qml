// Application launcher (SUPER + CTRL + RETURN). Slides down to the middle
// of the active screen: search on the left, applications on the right.
// Toggle:
//   quickshell -p ~/.config/panels ipc call launcher toggle
//
// Last opened first (from this launcher), then alphabetical order; when
// searching, the closest names come first.
//
// Two lists, shown by the icons at the bottom left: applications, Obsidian vaults.
//
// Keys: type = search, arrows/PageUp/PageDown = move in the grid, Enter = open,
//       Tab = other list, Esc = clear search, then close
//       Vaults: Right/Left = to the sync button of the vault and back

import QtQuick
import Quickshell
import Quickshell.Io
import "../shared"
import "../vaults"

Scope {
    id: root

    // Settings. Settings.get: chosen in the Settings app, default values in settings/defaults.json
    readonly property real zoom: Settings.get("launcherZoom") // size of everything in the panel
    readonly property int columns: Settings.get("launcherColumns") // applications per line
    readonly property int rows: Math.min(Settings.get("launcherRows"), // lines visible at once
        Math.floor(((win.screen?.height ?? 1080) - 2 * px(16) - 2 * Style.gap) / cellSize)) // that fit on the screen
    readonly property int cellSize: px(82) // square
    readonly property int panelWidth: 2 * (columns * cellSize + 2 * px(16)) // search | applications
    readonly property int listHeight: rows * cellSize
    readonly property real listDim: 0.5 // added behind the applications

    readonly property var modes: [
        { id: "apps", icon: "", title: "APPLICATIONS", hint: "Search…" },
        { id: "vaults", icon: "md.obsidian.Obsidian", title: "OBSIDIAN VAULTS", hint: "Filter…" }
    ]
    property int modeIndex: 0
    readonly property var mode: modes[modeIndex]
    readonly property bool onVaults: mode.id === "vaults"
    property bool vaultsRead: false // since the launcher opened

    property bool shown: false
    property string query: ""
    property int selected: 0
    property var opened: [] // ids of the applications, last opened first
    property var order: ({}) // id -> place in opened; updated when the launcher opens

    // Everything searchable is prepared once, not at each key press
    readonly property var apps: DesktopEntries.applications.values
        .filter(a => a && a.name && !a.noDisplay)
        .map(a => ({
            entry: a,
            name: plain(a.name),
            more: plain([a.genericName, ...(a.keywords ?? []), a.id].join(" "))
        }))
    readonly property var results: {
        const words = plain(query).split(/\s+/).filter(w => w);
        const list = [];
        for (const app of apps) {
            const rank = score(app, words);
            if (rank > 0)
                list.push({ app: app, rank: rank });
        }
        const place = r => order[r.app.entry.id] ?? Infinity;
        list.sort((a, b) => b.rank - a.rank || (place(a) < place(b) ? -1 : place(a) > place(b) ? 1 : 0) || a.app.name.localeCompare(b.app.name));
        return list.map(r => r.app.entry);
    }

    function px(n) { return Math.round(n * zoom); }
    // Lower case, without accents
    function plain(s) { return (s ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(); }
    // 0 = no match; name beginning > word beginning > inside the name > keywords
    function score(app, words) {
        let total = 1;
        for (const w of words) {
            if (app.name.startsWith(w)) total += 8;
            else if (app.name.split(/[\s\-_.(]+/).some(x => x.startsWith(w))) total += 6;
            else if (app.name.includes(w)) total += 3;
            else if (app.more.includes(w)) total += 1;
            else return 0;
        }
        return total;
    }

    function open() {
        win.toFocusedScreen();
        const places = {};
        opened.forEach((id, i) => places[id] = i);
        order = places;
        vaultsRead = false;
        setMode(0);
        shown = true;
        search.forceActiveFocus();
    }
    function close() { shown = false; }
    function setMode(index) {
        modeIndex = (index + modes.length) % modes.length;
        search.clear();
        selected = 0;
        list.positionViewAtBeginning();
        vaultList.reset();
        if (onVaults && !vaultsRead) {
            vaultsRead = true;
            vaultList.refresh();
        }
    }
    function move(delta) {
        selected = Math.max(0, Math.min(results.length - 1, selected + delta));
        list.positionViewAtIndex(selected, GridView.Contain);
    }
    function launch(app) {
        if (!app)
            return;
        close();
        opened = [app.id, ...opened.filter(id => id !== app.id)];
        history.setText(JSON.stringify(opened));
        // Drops the placeholders for files / links (%U, %f...)
        let command = app.command.filter(x => !/^%[a-zA-Z]$/.test(x));
        if (app.runInTerminal)
            command = ["sh", "-c", 'exec $(cat ~/.config/ml4w/settings/terminal.sh) -e "$@"', "sh", ...command];
        Quickshell.execDetached({
            command: command,
            workingDirectory: app.workingDirectory || Quickshell.env("HOME")
        });
    }

    FileView {
        id: history
        path: Quickshell.env("HOME") + "/.local/state/panels/opened-apps.json"
        printErrors: false // no file before the first launch
        onLoaded: {
            try { root.opened = JSON.parse(text()); } catch (e) { root.opened = []; }
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.shown ? root.close() : root.open(); }
        function close(): void { root.close(); }
    }

    SlidePanel {
        id: win
        layerName: "app-launcher"
        shown: root.shown
        onDismissed: root.close()
        centered: true
        middle: true
        implicitWidth: root.panelWidth
        implicitHeight: win.boxHeight + win.topGap // fixed: only the box changes size
        boxHeight: root.listHeight + 2 * root.px(16)

        Item {
            id: box
            anchors.fill: parent

            // Left: search
            Column {
                id: content
                x: root.px(16); y: root.px(16)
                width: parent.width / 2 - 2 * x
                spacing: root.px(10)

                Item {
                    width: parent.width
                    height: root.px(20)
                    Label {
                        text: root.mode.title
                        font.pixelSize: root.px(13)
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.5
                    }
                    Label {
                        anchors.right: parent.right
                        font.pixelSize: root.px(13)
                        text: root.onVaults ? vaultList.filtered.length : root.results.length
                    }
                }

                Rectangle {
                    width: parent.width
                    height: root.px(40)
                    color: Style.field
                    border.color: Style.outline
                    border.width: 1

                    TextInput {
                        id: search
                        anchors.fill: parent
                        anchors.leftMargin: root.px(12)
                        anchors.rightMargin: root.px(12)
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        focus: true
                        color: Style.on_surface
                        selectionColor: Style.primary
                        selectedTextColor: Style.on_primary
                        font.family: Style.fontFamily
                        font.pixelSize: root.px(16)
                        onTextChanged: {
                            root.query = text;
                            root.selected = 0;
                            list.positionViewAtBeginning();
                        }
                        Keys.onPressed: event => {
                            if (root.onVaults && vaultList.handleKey(event, search)) {
                                event.accepted = true;
                                return;
                            }
                            switch (event.key) {
                            case Qt.Key_Tab: root.setMode(root.modeIndex + 1); break;
                            case Qt.Key_Backtab: root.setMode(root.modeIndex - 1); break;
                            case Qt.Key_Left: root.move(-1); break;
                            case Qt.Key_Right: root.move(1); break;
                            case Qt.Key_Up: if (root.selected >= root.columns) root.move(-root.columns); break;
                            case Qt.Key_Down: root.move(root.columns); break;
                            case Qt.Key_PageUp: root.move(-root.columns * root.rows); break;
                            case Qt.Key_PageDown: root.move(root.columns * root.rows); break;
                            case Qt.Key_Return:
                            case Qt.Key_Enter: root.launch(root.results[root.selected]); break;
                            case Qt.Key_Escape: text ? clear() : root.close(); break;
                            default: return;
                            }
                            event.accepted = true;
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: search.text === ""
                            text: root.mode.hint
                            font.pixelSize: root.px(16)
                            opacity: 0.5
                        }
                    }
                }

                Label { // why a vault does not open or sync
                    width: parent.width
                    visible: root.onVaults && text !== ""
                    text: vaultList.problem
                    color: Style.error
                    font.pixelSize: root.px(12)
                    wrapMode: Text.Wrap
                }
            }

            // Bottom left: which list is shown
            Row {
                x: Math.round((parent.width / 2 - width) / 2)
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.px(16)
                spacing: root.px(8)
                Repeater {
                    model: root.modes
                    Rectangle {
                        id: tab
                        required property var modelData
                        required property int index
                        readonly property bool current: root.modeIndex === index
                        width: root.px(40); height: root.px(32)
                        color: current ? Style.selection : "transparent"
                        Item {
                            anchors.centerIn: parent
                            width: root.px(20); height: width
                            opacity: tab.current ? 1 : tabMouse.containsMouse ? 0.8 : 0.45
                            Grid { // no icon: 9 white squares
                                anchors.centerIn: parent
                                visible: !tab.modelData.icon
                                columns: 3
                                spacing: root.px(2)
                                Repeater {
                                    model: 9
                                    Rectangle { width: root.px(4); height: width; color: "white" }
                                }
                            }
                            Image {
                                anchors.fill: parent
                                visible: tab.modelData.icon !== ""
                                sourceSize: Qt.size(96, 96)
                                source: tab.modelData.icon ? Quickshell.iconPath(tab.modelData.icon) : ""
                            }
                        }
                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setMode(tab.index)
                        }
                    }
                }
            }

            // Right: applications or vaults
            Rectangle {
                anchors.right: parent.right
                width: parent.width / 2
                height: parent.height
                color: Qt.alpha(Style.surface, root.listDim)

                GridView {
                    id: list
                    anchors.fill: parent
                    anchors.margins: root.px(16)
                    visible: !root.onVaults && count > 0
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    cellWidth: root.cellSize
                    cellHeight: root.cellSize
                    model: root.results

                    delegate: Rectangle {
                        id: tile
                        required property var modelData
                        required property int index
                        width: list.cellWidth
                        height: list.cellHeight
                        color: root.selected === index ? Style.selection : "transparent"

                        Image {
                            id: icon
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: root.px(14) // icon + one line of text centered in the square
                            width: root.px(36); height: width
                            sourceSize: Qt.size(128, 128)
                            asynchronous: true
                            source: tile.modelData ? Quickshell.iconPath(tile.modelData.icon, "application-x-executable") : ""
                        }
                        Label {
                            anchors.top: icon.bottom
                            anchors.topMargin: root.px(4)
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: root.px(5)
                            anchors.rightMargin: root.px(5)
                            horizontalAlignment: Text.AlignHCenter
                            text: tile.modelData ? tile.modelData.name : ""
                            font.pixelSize: root.px(11)
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: root.selected = tile.index
                            onClicked: root.launch(tile.modelData)
                        }
                    }
                }

                Image {
                    id: vaultLogo
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.px(20)
                    width: root.px(56); height: width
                    visible: root.onVaults
                    sourceSize: Qt.size(256, 256)
                    source: Quickshell.iconPath("md.obsidian.Obsidian")
                }
                VaultList {
                    id: vaultList
                    anchors.fill: parent
                    anchors.margins: root.px(16)
                    anchors.topMargin: vaultLogo.y + vaultLogo.height + root.px(16)
                    visible: root.onVaults
                    zoom: root.zoom
                    shown: root.shown && root.onVaults
                    query: root.onVaults ? root.query : ""
                    onLaunched: root.close()
                }

                Label {
                    visible: !root.onVaults && root.results.length === 0
                    anchors.centerIn: parent
                    opacity: 0.7
                    font.pixelSize: root.px(15)
                    text: "No match"
                }
            }
        }
    }
}
