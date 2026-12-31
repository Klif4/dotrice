// Claude usage (SUPER + U): session and week limits, recent activity.
// Slides down from the top right of the active screen. Commands:
//   quickshell -p ~/.config/panels ipc call usage toggle
//   quickshell -p ~/.config/panels ipc call usage refresh
//
// The numbers come from /usage in Claude Code (usage.sh), read again at
// each opening and every minute while the panel is open.
//
// Keys: R or Enter = refresh, Esc = close

import QtQuick
import Quickshell
import Quickshell.Io
import "../shared"

Scope {
    id: root

    // @config Panels: Claude usage
    // Settings
    readonly property int panelWidth: 400
    readonly property int refreshMs: 60000 // while open
    readonly property int warnAt: 80 // percent: the bar takes the error color

    property bool shown: false
    property var limits: [] // { name, percent, detail, reset }
    property var activity: [] // { name, detail }
    property string updated: ""
    property string error: ""

    function open() {
        win.toFocusedScreen();
        refresh();
        shown = true;
        box.forceActiveFocus();
    }
    function close() { shown = false; }
    function refresh() { reader.running = true; } // no effect if already running

    // "Current session: 2% used · 2h 38m of 5h · resets Dec 25, 10:20am (Europe/Budapest)"
    // "Last 24h · 207 requests · 22 sessions"
    function parse(text) {
        const newLimits = [], newActivity = [];
        for (const line of text.split("\n")) {
            const limit = line.match(/^(.+?): (\d+(?:\.\d+)?)% used(.*)$/);
            if (limit) {
                const parts = limit[3].split(" · ").map(s => s.trim()).filter(s => s);
                const reset = parts.find(s => s.startsWith("resets ")) ?? "";
                newLimits.push({
                    name: limit[1].replace(/^Current (\w)/, (_, c) => c.toUpperCase()),
                    percent: Number(limit[2]),
                    detail: parts.filter(s => s !== reset).join("  ·  "),
                    reset: reset.replace(/^r/, "R").replace(/ \([^)]*\)$/, "") // without the time zone
                });
                continue;
            }
            const recent = line.match(/^(Last \w+) · (.+)$/);
            if (recent)
                newActivity.push({ name: recent[1], detail: recent[2].replace(/ · /g, "  ·  ") });
        }
        if (!newLimits.length)
            return false;
        limits = newLimits;
        activity = newActivity;
        updated = Qt.formatTime(new Date(), "HH:mm");
        return true;
    }

    Process {
        id: reader
        command: [Quickshell.shellPath("usage/usage.sh")]
        stdout: StdioCollector { id: output }
        stderr: StdioCollector { id: problem }
        onExited: code => { // after an error, the last numbers stay visible
            if (code === 0 && root.parse(output.text))
                root.error = "";
            else
                root.error = code === 124 ? "Claude Code did not answer"
                    : (problem.text.trim() || output.text.trim()).split("\n")[0] || "Usage not available";
        }
    }
    Timer {
        interval: root.refreshMs
        repeat: true
        running: root.shown
        onTriggered: root.refresh()
    }

    IpcHandler {
        target: "usage"
        function toggle(): void { root.shown ? root.close() : root.open(); }
        function close(): void { root.close(); }
        function refresh(): void { root.refresh(); }
    }

    SlidePanel {
        id: win
        layerName: "usage-panel"
        shown: root.shown
        onDismissed: root.close()
        animateHeight: true
        implicitWidth: root.panelWidth
        implicitHeight: 800 // fixed: only the box changes size
        boxHeight: content.implicitHeight + 32

        Item {
            id: box
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                switch (event.key) {
                case Qt.Key_R:
                case Qt.Key_Return:
                case Qt.Key_Enter: if (!event.isAutoRepeat) root.refresh(); break;
                case Qt.Key_Escape: root.close(); break;
                default: return;
                }
                event.accepted = true;
            }

            Column {
                id: content
                x: 16; y: 16
                width: parent.width - 32
                spacing: 8

                Item {
                    width: parent.width
                    height: 34
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "CLAUDE USAGE"
                        color: Style.primary
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.5
                    }
                    Image {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 45; height: 25
                        sourceSize: Qt.size(width, height)
                        source: "claude-code.svg"
                    }
                }

                Repeater {
                    model: root.limits
                    Rectangle {
                        id: tile
                        required property var modelData
                        readonly property color ink: modelData.percent >= root.warnAt ? Style.error : Style.primary
                        width: content.width
                        height: rows.implicitHeight + 24
                        color: Style.field
                        Column {
                            id: rows
                            x: 12; y: 12
                            width: parent.width - 24
                            spacing: 8
                            Item {
                                width: parent.width
                                height: percent.implicitHeight
                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - percent.width - 8
                                    elide: Text.ElideRight
                                    text: tile.modelData.name
                                    font.weight: Font.DemiBold
                                }
                                Label {
                                    id: percent
                                    anchors.right: parent.right
                                    text: tile.modelData.percent + "%"
                                    color: tile.ink
                                    font.pixelSize: 22
                                    font.weight: Font.DemiBold
                                }
                            }
                            Rectangle {
                                width: parent.width
                                height: 8
                                color: Qt.alpha(Style.on_surface, 0.15)
                                Rectangle {
                                    width: parent.width * Math.min(1, tile.modelData.percent / 100)
                                    height: parent.height
                                    color: tile.ink
                                }
                            }
                            Item {
                                width: parent.width
                                height: reset.implicitHeight
                                Label {
                                    id: reset
                                    text: tile.modelData.reset
                                    font.pixelSize: 13
                                    opacity: 0.8
                                }
                                Label {
                                    anchors.right: parent.right
                                    text: tile.modelData.detail
                                    font.pixelSize: 13
                                    opacity: 0.8
                                }
                            }
                        }
                    }
                }

                Column { // this computer only
                    visible: root.activity.length > 0
                    width: parent.width
                    topPadding: 8
                    spacing: 6
                    Label {
                        text: "On this computer"
                        font.pixelSize: 13
                        opacity: 0.8
                    }
                    Repeater {
                        model: root.activity
                        Item {
                            id: line
                            required property var modelData
                            width: content.width
                            height: period.implicitHeight
                            Label { id: period; text: line.modelData.name }
                            Label { anchors.right: parent.right; text: line.modelData.detail }
                        }
                    }
                }

                Label {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: root.error || (root.updated ? "Updated at " + root.updated : "Reading usage…")
                    color: root.error ? Style.error : Style.on_surface
                    font.pixelSize: 13
                    opacity: root.error ? 1 : 0.6
                }
            }
        }
    }
}
