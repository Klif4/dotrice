// Application launcher (SUPER + CTRL + RETURN). Slides down to the middle
// of the active screen: search on the left, applications on the right.
// Toggle:
//   quickshell -p ~/.config/panels ipc call launcher toggle
//
// Last opened first (from this launcher), then alphabetical order; when
// searching, the closest names come first.
//
// Keys: type = search, Up/Down/PageUp/PageDown = move, Enter = open,
//       Esc = clear search, then close

import QtQuick
import Quickshell
import Quickshell.Io
import "../shared"

Scope {
    id: root

    // Settings
    readonly property real zoom: 1.4 // size of everything in the panel
    readonly property int panelWidth: px(720)
    readonly property int maxRows: 9
    readonly property int rowHeight: px(54)
    readonly property real listDim: 0.5 // added behind the applications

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
        search.clear();
        selected = 0;
        shown = true;
        list.positionViewAtBeginning();
        search.forceActiveFocus();
    }
    function close() { shown = false; }
    function move(delta) {
        selected = Math.max(0, Math.min(results.length - 1, selected + delta));
        list.positionViewAtIndex(selected, ListView.Contain);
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
        boxHeight: root.maxRows * root.rowHeight + 2 * root.px(16)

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
                        text: "APPLICATIONS"
                        font.pixelSize: root.px(13)
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.5
                    }
                    Label {
                        anchors.right: parent.right
                        font.pixelSize: root.px(13)
                        text: root.results.length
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
                            switch (event.key) {
                            case Qt.Key_Up: root.move(-1); break;
                            case Qt.Key_Down: root.move(1); break;
                            case Qt.Key_PageUp: root.move(-root.maxRows); break;
                            case Qt.Key_PageDown: root.move(root.maxRows); break;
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
                            text: "Search…"
                            font.pixelSize: root.px(16)
                            opacity: 0.5
                        }
                    }
                }
            }
            // Right: applications
            Rectangle {
                anchors.right: parent.right
                width: parent.width / 2
                height: parent.height
                color: Qt.alpha(Style.surface, root.listDim)

                ListView {
                    id: list
                    anchors.fill: parent
                    anchors.margins: root.px(16)
                    visible: count > 0
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.results

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        width: list.width
                        height: root.rowHeight
                        color: root.selected === index ? Style.selection : "transparent"

                        Image {
                            id: icon
                            x: root.px(10)
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.px(30); height: width
                            sourceSize: Qt.size(96, 96)
                            asynchronous: true
                            source: row.modelData ? Quickshell.iconPath(row.modelData.icon, "application-x-executable") : ""
                        }
                        Label {
                            anchors.left: icon.right
                            anchors.leftMargin: root.px(14)
                            anchors.right: parent.right
                            anchors.rightMargin: root.px(10)
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData ? row.modelData.name : ""
                            font.pixelSize: root.px(16)
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: root.selected = row.index
                            onClicked: root.launch(row.modelData)
                        }
                    }
                }

                Label {
                    visible: root.results.length === 0
                    anchors.centerIn: parent
                    opacity: 0.7
                    font.pixelSize: root.px(15)
                    text: "No match"
                }
            }
        }
    }
}
