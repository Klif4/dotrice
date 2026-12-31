// Clipboard history (SUPER + V), on top of cliphist. Slides down from the top
// right of the active screen.
// Toggle:
//   quickshell -p ~/.config/panels ipc call clipboard toggle
//
// Keys: type = search, Up/Down/PageUp/PageDown = move, Enter = copy,
//       Shift+Delete = remove from the history, Esc = clear search, then close

import QtQuick
import Quickshell
import Quickshell.Io
import "../shared"

Scope {
    id: root

    // @config Panels: Clipboard
    // Settings
    readonly property int panelWidth: 500
    readonly property int maxListHeight: 442
    readonly property int rowHeight: 34
    readonly property int imageRowHeight: 72

    property bool shown: false
    property bool loaded: false
    property var entries: [] // {id, text, image}
    property string query: ""
    property int selected: 0
    property string error: ""

    readonly property var filtered: {
        const words = query.toLowerCase().split(/\s+/).filter(w => w);
        return words.length === 0 ? entries
            : entries.filter(e => words.every(w => e.text.toLowerCase().includes(w)));
    }
    readonly property int listHeight: {
        let h = 0;
        for (const e of filtered) {
            h += e.image ? imageRowHeight : rowHeight;
            if (h >= maxListHeight)
                return maxListHeight;
        }
        return h;
    }

    function open() {
        win.toFocusedScreen();
        error = "";
        search.clear();
        selected = 0;
        refresh();
        shown = true;
        list.positionViewAtBeginning();
        search.forceActiveFocus();
    }
    function close() {
        shown = false;
        Quickshell.execDetached([Quickshell.shellPath("clipboard/clip.sh"), "clean"]);
    }
    function move(delta) {
        selected = Math.max(0, Math.min(filtered.length - 1, selected + delta));
        list.positionViewAtIndex(selected, ListView.Contain);
    }
    function refresh() { lister.running = true; }
    function run(action, entry) {
        if (!entry || worker.running)
            return;
        error = "";
        worker.action = action;
        worker.command = [Quickshell.shellPath("clipboard/clip.sh"), action, entry.id];
        worker.running = true;
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void { root.shown ? root.close() : root.open(); }
        function close(): void { root.close(); }
    }

    Process {
        id: lister
        command: [Quickshell.shellPath("clipboard/clip.sh"), "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.entries = text.split("\n").filter(l => l.includes("\t")).map(l => {
                    const tab = l.indexOf("\t");
                    const raw = l.slice(tab + 1);
                    const img = raw.match(/^\[\[ binary data (.+) (\w+) (\d+x\d+) \]\]$/);
                    return {
                        id: l.slice(0, tab),
                        image: img !== null,
                        text: img ? "Image  " + img[3] + "  " + img[2].toUpperCase() + "  " + img[1]
                                  : raw.trim() || "(blank)"
                    };
                });
                root.loaded = true;
                root.move(0);
            }
        }
    }
    Process {
        id: worker
        property string action
        onExited: code => {
            if (code !== 0)
                root.error = action === "copy" ? "Could not copy this entry" : "Could not delete this entry";
            else if (action === "copy")
                root.close();
            if (action === "delete")
                root.refresh();
        }
    }

    SlidePanel {
        id: win
        layerName: "clipboard-panel"
        shown: root.shown
        onDismissed: root.close()
        implicitWidth: root.panelWidth
        implicitHeight: root.maxListHeight + 180 // fixed: only the box changes size
        boxHeight: content.implicitHeight + 32

        Item {
            id: box
            anchors.fill: parent

            Column {
                id: content
                x: 16; y: 16
                width: parent.width - 32
                spacing: 10

                Item {
                    width: parent.width
                    height: 20
                    Label {
                        text: "CLIPBOARD"
                        color: Style.primary
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.5
                    }
                    Label {
                        anchors.right: parent.right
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
                            list.positionViewAtBeginning();
                        }

                        Keys.onPressed: event => {
                            switch (event.key) {
                            case Qt.Key_Up: root.move(-1); break;
                            case Qt.Key_Down: root.move(1); break;
                            case Qt.Key_PageUp: root.move(-10); break;
                            case Qt.Key_PageDown: root.move(10); break;
                            case Qt.Key_Return:
                            case Qt.Key_Enter: root.run("copy", root.filtered[root.selected]); break;
                            case Qt.Key_Escape: text ? clear() : root.close(); break;
                            case Qt.Key_Delete:
                                if (!(event.modifiers & Qt.ShiftModifier))
                                    return;
                                root.run("delete", root.filtered[root.selected]);
                                break;
                            default: return;
                            }
                            event.accepted = true;
                        }

                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: search.text === ""
                            text: "Search…"
                            font.pixelSize: 16
                            opacity: 0.5
                        }
                    }
                }

                ListView {
                    id: list
                    width: parent.width
                    height: root.listHeight
                    visible: count > 0
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.filtered

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        width: list.width
                        height: modelData.image ? root.imageRowHeight : root.rowHeight
                        color: root.selected === index ? Style.selection : "transparent"

                        Process {
                            command: [Quickshell.shellPath("clipboard/clip.sh"), "thumb", row.modelData.id]
                            running: row.modelData.image && root.shown
                            stdout: StdioCollector { onStreamFinished: thumb.source = text ? "file://" + text : "" }
                        }
                        Image {
                            id: thumb
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            visible: row.modelData.image
                            width: visible ? 100 : 0
                            height: parent.height - 12
                            fillMode: Image.PreserveAspectFit
                            horizontalAlignment: Image.AlignLeft
                            sourceSize: Qt.size(200, 120)
                            asynchronous: true
                            cache: false
                        }
                        Label {
                            anchors.left: thumb.right
                            anchors.leftMargin: row.modelData.image ? 12 : 0
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.text
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: root.selected = row.index
                            onClicked: root.run("copy", row.modelData)
                        }
                    }
                }

                Label {
                    visible: root.loaded && root.filtered.length === 0
                    leftPadding: 10
                    opacity: 0.7
                    text: root.query ? "No match" : "The history is empty"
                }
                Label {
                    leftPadding: 10
                    font.pixelSize: 12
                    color: root.error ? Style.error : Style.on_surface
                    opacity: root.error ? 1 : 0.6
                    text: root.error || "Enter: copy    Shift+Del: remove    Esc: close"
                }
            }
        }
    }
}
