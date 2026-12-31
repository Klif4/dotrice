// Keyboard shortcuts (SUPER + CTRL + K). Slides down at the top center of the active screen.
// Toggle:
//   quickshell -p ~/.config/panels ipc call shortcuts toggle
//
// Read from Hyprland each time it opens: a new shortcut shows up by itself,
// named after its "description" in the config.
//
// Keys: type = search (action or keys), Up/Down/PageUp/PageDown = scroll,
//       Esc = clear search, then close

import QtQuick
import Quickshell
import Quickshell.Io
import "../shared"

Scope {
    id: root

    // @config Panels: Shortcuts list
    // Settings
    readonly property int panelWidth: 680
    readonly property int maxListHeight: 680
    readonly property int rowHeight: 36

    // Modifiers, in display order (bits of Hyprland's modmask)
    readonly property var modifiers: [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]]
    // Groups in this order; other combinations come next, single keys last
    readonly property var groupOrder: [64, 68, 65, 72, 69]
    readonly property var keyNames: ({
        "left": "←", "right": "→", "up": "↑", "down": "↓",
        "return": "ENTER", "print": "PRINT SCREEN",
        "mouse:272": "LEFT CLICK", "mouse:273": "RIGHT CLICK",
        "mouse_down": "SCROLL DOWN", "mouse_up": "SCROLL UP",
        "xf86audioraisevolume": "VOLUME +", "xf86audiolowervolume": "VOLUME −",
        "xf86audiomute": "MUTE", "xf86audiomicmute": "MIC MUTE",
        "xf86monbrightnessup": "BRIGHTNESS +", "xf86monbrightnessdown": "BRIGHTNESS −",
        "xf86audionext": "NEXT", "xf86audioprev": "PREVIOUS",
        "xf86audioplay": "PLAY", "xf86audiopause": "PAUSE"
    })
    // Shortcuts that ML4W's config leaves without a description
    readonly property var missingNames: ({
        "65 right": "Increase window width", "65 left": "Reduce window width",
        "65 down": "Increase window height", "65 up": "Reduce window height",
        "65 s": "Move window to the scratchpad"
    })

    property bool shown: false
    property var entries: [] // {mask, keys, text, search}
    property string query: ""
    property string error: ""

    readonly property var filtered: {
        const words = plain(query).split(/[\s+]+/).filter(w => w);
        // A single character is a key: "ctrl k" does not find "workspace"
        return entries.filter(e => words.every(w => e.search.includes(w.length === 1 ? " " + w + " " : w)));
    }
    // The same, with a title before each group
    readonly property var rows: {
        const list = [];
        let mask = -1;
        for (const e of filtered) {
            if (e.mask !== mask) {
                mask = e.mask;
                list.push({ title: modNames(mask).join(" + ") || "SINGLE KEYS" });
            }
            list.push(e);
        }
        return list;
    }

    // Lower case, without accents
    function plain(s) { return (s ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(); }
    function modNames(mask) { return modifiers.filter(m => mask & m[0]).map(m => m[1]); }

    function parse(binds) {
        const found = new Map(); // one entry per shortcut, one for each numbered series
        for (const b of binds) {
            const key = b.key.toLowerCase();
            if (key.startsWith("switch:")) // laptop lid
                continue;
            const text = b.description || missingNames[b.modmask + " " + key] || "(no description)";
            const series = text.match(/^(.*workspace) (\d+)$/); // "Focus workspace 1" to 10: a single row
            const words = [text, series ? "" : b.key, keyNames[key] ?? "", ...modNames(b.modmask)].join(" ");
            const id = b.modmask + " " + (series ? series[1] : key + " " + text);
            const e = found.get(id) ?? { mask: b.modmask, text: text, key: keyNames[key] ?? b.key.toUpperCase(), search: "", numbers: [] };
            e.search += " " + plain(words) + " ";
            if (series) {
                e.numbers.push(Number(series[2]));
                if (e.numbers.length > 1) {
                    const first = Math.min(...e.numbers), last = Math.max(...e.numbers);
                    e.text = series[1] + " " + first + " – " + last;
                    e.key = first % 10 + " – " + last % 10; // number row, whatever the layout
                }
            }
            found.set(id, e);
        }
        const place = mask => mask === 0 ? 1000 : groupOrder.includes(mask) ? groupOrder.indexOf(mask) : 100 + mask;
        return [...found.values()]
            .map(e => ({ mask: e.mask, text: e.text, search: e.search, keys: [...modNames(e.mask), e.key] }))
            .sort((a, b) => place(a.mask) - place(b.mask) || a.text.localeCompare(b.text));
    }

    function open() {
        win.toFocusedScreen();
        search.clear();
        lister.running = true;
        shown = true;
        list.positionViewAtBeginning();
        search.forceActiveFocus();
    }
    function close() { shown = false; }
    function scroll(delta) {
        const end = Math.max(0, list.contentHeight - list.height);
        list.contentY = list.originY + Math.max(0, Math.min(end, list.contentY - list.originY + delta));
    }

    Process {
        id: lister
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.entries = root.parse(JSON.parse(text));
                    root.error = "";
                } catch (e) {
                    root.error = "Could not read the shortcuts from Hyprland";
                }
            }
        }
    }

    IpcHandler {
        target: "shortcuts"
        function toggle(): void { root.shown ? root.close() : root.open(); }
        function close(): void { root.close(); }
    }

    SlidePanel {
        id: win
        layerName: "shortcuts-panel"
        shown: root.shown
        onDismissed: root.close()
        centered: true
        implicitWidth: root.panelWidth
        implicitHeight: win.boxHeight + win.topGap
        boxHeight: content.implicitHeight + 40

        Item {
            id: box
            anchors.fill: parent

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
                        text: "SHORTCUTS"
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
                            list.positionViewAtBeginning();
                        }
                        Keys.onPressed: event => {
                            switch (event.key) {
                            case Qt.Key_Up: root.scroll(-2 * root.rowHeight); break;
                            case Qt.Key_Down: root.scroll(2 * root.rowHeight); break;
                            case Qt.Key_PageUp: root.scroll(root.rowHeight - list.height); break;
                            case Qt.Key_PageDown: root.scroll(list.height - root.rowHeight); break;
                            case Qt.Key_Escape: text ? clear() : root.close(); break;
                            default: return;
                            }
                            event.accepted = true;
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: search.text === ""
                            text: "Search an action or keys…"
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

                        delegate: Item {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool isTitle: modelData.title !== undefined
                            width: list.width
                            height: root.rowHeight

                            Label {
                                visible: row.isTitle
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 8
                                text: row.modelData.title ?? ""
                                color: Style.primary
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                font.letterSpacing: 1.5
                            }

                            Rectangle {
                                visible: !row.isTitle
                                anchors.fill: parent
                                anchors.bottomMargin: 2
                                color: hover.hovered ? Style.selection : Style.field
                                HoverHandler { id: hover }

                                Label {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.right: caps.left
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: row.modelData.text ?? ""
                                    elide: Text.ElideRight
                                }
                                Row {
                                    id: caps
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Repeater {
                                        model: row.modelData.keys ?? []
                                        Rectangle { // one key
                                            required property string modelData
                                            width: Math.max(height, cap.implicitWidth + 14)
                                            height: 24
                                            color: Style.field
                                            border.color: Style.outline
                                            border.width: 1
                                            Label {
                                                id: cap
                                                anchors.centerIn: parent
                                                text: parent.modelData
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                            }
                                        }
                                    }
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
                    text: root.error || "Type: search   ·   ↑ ↓: scroll   ·   Esc: close"
                    color: root.error ? Style.error : Style.on_surface
                    font.pixelSize: 13
                    opacity: root.error ? 1 : 0.6
                }
            }
        }
    }
}
