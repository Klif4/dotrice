// Config menu ("Hypr Settings" in the launcher). Slides down at the top center of the
// active screen. Choosing a setting opens its file in nvim, at the right line (edit.sh).
//   quickshell -p ~/.config/panels ipc call config toggle
//
// The list is read from the files each time it opens. To add a setting, write a
// comment just above its lines, in any .lua, .qml, .py, .sh, .conf, .ini or .css file:
// two dashes, two slashes, a # or a CSS comment, then "@config Group: Title".
//
// Keys: type = search, Up/Down/PageUp/PageDown = move, Enter = edit,
//       Esc = clear search, then close

import QtQuick
import Quickshell
import Quickshell.Io
import "../shared"

Scope {
    id: root

    // @config Panels: Config menu
    // Settings
    readonly property int panelWidth: 680
    readonly property int maxListHeight: 680
    readonly property int rowHeight: 36
    // Groups in this order; the others come next
    readonly property var groupOrder: ["Appearance", "Windows", "Input", "Screens", "Lock screen", "Terminal", "Panel style", "Panels", "Shortcuts", "System"]

    readonly property string folder: Quickshell.env("HOME") + "/.config/hypr-custom/"

    property bool shown: false
    property var entries: [] // {group, title, file, line, search}
    property string query: ""
    property int selected: 0 // in filtered
    property string error: ""

    readonly property var filtered: {
        const words = plain(query).split(/\s+/).filter(w => w);
        return entries.filter(e => words.every(w => e.search.includes(w)));
    }
    // The same, with a title before each group
    readonly property var rows: {
        const list = [];
        let group = "";
        filtered.forEach((e, i) => {
            if (e.group !== group) {
                group = e.group;
                list.push({ heading: group });
            }
            list.push({ entry: e, place: i });
        });
        return list;
    }

    // Lower case, without accents
    function plain(s) { return (s ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(); }

    // Lines of grep: "./hyprland/input/input.lua:6:-- @config Input: Mouse focus"
    function parse(text) {
        const found = [];
        for (const line of text.split("\n")) {
            const m = line.match(/^\.\/(.+?):(\d+):.*?@config ([^:]+): (.+?)( \*\/)?$/);
            if (m)
                found.push({ group: m[3].trim(), title: m[4].trim(), file: m[1], line: Number(m[2]) + 1,
                    search: plain([m[3], m[4], m[1]].join(" ")) });
        }
        const place = g => groupOrder.includes(g) ? groupOrder.indexOf(g) : groupOrder.length;
        return found.sort((a, b) => place(a.group) - place(b.group) || a.group.localeCompare(b.group)
            || a.file.localeCompare(b.file) || a.line - b.line);
    }

    function open() {
        win.toFocusedScreen();
        search.clear();
        selected = 0;
        finder.running = true;
        shown = true;
        list.lastMouse = null;
        toTop();
        search.forceActiveFocus();
    }
    function close() { shown = false; }
    function move(delta) {
        selected = Math.max(0, Math.min(filtered.length - 1, selected + delta));
        // Keeps one more row visible on each side: the title of the group, or the next setting
        const index = rows.findIndex(r => r.place === selected);
        const from = scroller.running ? scroller.to : list.contentY;
        const y = Math.max((index + 2) * rowHeight - list.height, Math.min((index - 1) * rowHeight, from));
        const target = Math.max(0, Math.min(list.contentHeight - list.height, y));
        if (target === from)
            return;
        scroller.to = target;
        scroller.restart();
    }
    function toTop() {
        scroller.stop();
        list.positionViewAtBeginning();
    }
    function edit(entry) {
        if (!entry)
            return;
        close();
        Quickshell.execDetached({
            command: ["kitty", "-e",
                folder + "panels/config/edit.sh", folder + entry.file, String(entry.line)],
            workingDirectory: folder
        });
    }

    Process {
        id: finder
        workingDirectory: root.folder
        command: ["grep", "-rnE", "--include=*.lua", "--include=*.qml", "--include=*.py", "--include=*.sh", "--include=*.conf",
            "--include=*.ini", "--include=*.css",
            "^\\s*(--|//|#|/\\*) @config [^:]+: .+", "."]
        stdout: StdioCollector {
            onStreamFinished: {
                root.entries = root.parse(text);
                root.error = root.entries.length ? "" : "No @config comment found in " + root.folder;
            }
        }
    }

    IpcHandler {
        target: "config"
        function toggle(): void { root.shown ? root.close() : root.open(); }
        function open(): void { root.open(); }
        function close(): void { root.close(); }
    }

    SlidePanel {
        id: win
        layerName: "config-panel"
        shown: root.shown
        onDismissed: root.close()
        centered: true
        implicitWidth: root.panelWidth
        implicitHeight: win.boxHeight + win.topGap
        boxHeight: content.implicitHeight + 40

        Column {
            id: content
            x: 20; y: 20
            width: parent.width - 40
            spacing: 14

            Item {
                width: parent.width
                height: 20
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CONFIG"
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.5
                }
                Label {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: 13
                    opacity: 0.7
                    text: root.query ? root.filtered.length + " / " + root.entries.length : root.entries.length
                }
            }

            Rectangle {
                width: parent.width
                height: 40
                color: Style.field
                border.color: Style.outline
                border.width: 1

                TextInput {
                    id: search
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    focus: true
                    color: Style.on_surface
                    selectionColor: Style.primary
                    selectedTextColor: Style.on_primary
                    font.family: Style.fontFamily
                    font.pixelSize: 16
                    onTextChanged: {
                        root.query = text;
                        root.selected = 0;
                        root.toTop();
                    }
                    Keys.onPressed: event => {
                        const page = Math.floor(list.height / root.rowHeight) - 1;
                        switch (event.key) {
                        case Qt.Key_Up: root.move(-1); break;
                        case Qt.Key_Down: root.move(1); break;
                        case Qt.Key_PageUp: root.move(-page); break;
                        case Qt.Key_PageDown: root.move(page); break;
                        case Qt.Key_Return:
                        case Qt.Key_Enter: root.edit(root.filtered[root.selected]); break;
                        case Qt.Key_Escape: text ? clear() : root.close(); break;
                        default: return;
                        }
                        event.accepted = true;
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: search.text === ""
                        text: "Search a setting…"
                        font.pixelSize: 16
                        opacity: 0.5
                    }
                }
            }

            Item { // fixed height: the panel does not jump while searching
                width: parent.width
                height: Math.min(root.maxListHeight, (win.screen?.height ?? 1080) - 220)

                ListView {
                    id: list
                    anchors.fill: parent
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.rows
                    cacheBuffer: 10000 // every row exists: the scroll position is always exact
                    onMovementStarted: scroller.stop()

                    NumberAnimation {
                        id: scroller
                        target: list
                        property: "contentY"
                        duration: 120
                        easing.type: Easing.OutCubic
                    }

                    // Rows sliding under a still mouse do not take the selection
                    property var lastMouse: null
                    function mouseMoved(point) {
                        const moved = lastMouse !== null && (point.x !== lastMouse.x || point.y !== lastMouse.y);
                        lastMouse = point;
                        return moved;
                    }

                    delegate: Item {
                        id: row
                        required property var modelData
                        readonly property var entry: modelData.entry ?? null
                        width: list.width
                        height: root.rowHeight

                        Label {
                            visible: !row.entry
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 8
                            text: (row.modelData.heading ?? "").toUpperCase()
                            color: Style.primary
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            font.letterSpacing: 1.5
                        }

                        Rectangle {
                            visible: row.entry !== null
                            anchors.fill: parent
                            anchors.bottomMargin: 2
                            color: row.modelData.place === root.selected ? Style.selection : Style.field

                            Label {
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                anchors.right: place.left
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.entry?.title ?? ""
                                elide: Text.ElideRight
                            }
                            Label {
                                id: place
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.entry ? row.entry.file.split("/").pop() + ":" + row.entry.line : ""
                                font.pixelSize: 12
                                opacity: 0.6
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: mouse => {
                                    if (list.mouseMoved(mapToItem(list, mouse.x, mouse.y)))
                                        root.selected = row.modelData.place;
                                }
                                onClicked: root.edit(row.entry)
                            }
                        }
                    }
                }
                Label {
                    anchors.centerIn: parent
                    visible: root.query !== "" && root.filtered.length === 0
                    opacity: 0.7
                    text: "No match"
                }
            }

            Label {
                width: parent.width
                text: root.error || "Type: search   ·   ↑ ↓: move   ·   Enter: edit in nvim   ·   Esc: close"
                color: root.error ? Style.error : Style.on_surface
                font.pixelSize: 13
                opacity: root.error ? 1 : 0.6
            }
        }
    }
}
