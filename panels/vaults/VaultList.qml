// The vaults of ~/Work/Obsidian with their sync state: rows, git and keys.
// Used by the launcher (Launcher.qml).
//
// Dot of a vault: green = same as GitHub, orange = not synced, red = error,
// none = no git repo

import QtQuick
import Quickshell
import Quickshell.Io
import "../shared"

Item {
    id: root

    // Given by the panel
    required property real zoom
    required property bool shown
    required property string query
    property int maxRows: 9
    readonly property int rowHeight: px(34)
    signal launched // a vault opens: the panel can close

    readonly property color syncedColor: "#7fc98f"
    readonly property color unsyncedColor: "#f0b35a"

    property bool loaded: false
    property var vaults: [] // {name, id}; no id = never opened in Obsidian
    property int selected: 0
    property string error: ""
    property var repos: ({}) // vault name -> {state, message}
    property var pending: ({}) // vault name -> true while it syncs
    property var progress: ({}) // vault name -> {reached: index in steps, failed}, while its line is shown
    readonly property var steps: [
        { id: "commit", text: "Commit" }, { id: "pull", text: "Pull" }, { id: "push", text: "Push" }
    ]
    // Vaults that are not the same as GitHub: the only ones with something to sync
    readonly property var syncable: Object.keys(repos).filter(name => repos[name].state !== "synced")
    onSyncableChanged: { // the selected button may be gone
        const vault = filtered[selected];
        if (onSync && !(vault && syncable.includes(vault.name)))
            onSync = false;
    }
    property bool onSync: false // the sync button of the selected vault is selected, not its name
    readonly property string repoError: {
        const vault = filtered[selected];
        const repo = vault ? repos[vault.name] : null;
        return repo && repo.state === "error" ? repo.message : "";
    }

    readonly property var filtered: {
        const words = plain(query).split(/\s+/).filter(w => w);
        return vaults.filter(v => words.every(w => plain(v.name).includes(w)));
    }

    readonly property string problem: error || repoError

    onQueryChanged: reset()

    function px(n) { return Math.round(n * zoom); }
    // Lower case, without accents
    function plain(s) { return s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(); }

    function reset() {
        error = "";
        selected = 0;
        onSync = false;
        list.positionViewAtBeginning();
    }
    // Reads the vaults and their state again
    function refresh() {
        lister.running = true;
        checker.fetched = false;
        checker.running = true;
    }
    // Key pressed in the text field of the panel; false = not for the list
    function handleKey(event, input) {
        switch (event.key) {
        case Qt.Key_Up: move(-1); return true;
        case Qt.Key_Down: move(1); return true;
        case Qt.Key_PageUp: move(-maxRows); return true;
        case Qt.Key_PageDown: move(maxRows); return true;
        case Qt.Key_Right: {
            // Inside the filter text, the arrow moves the cursor
            const vault = filtered[selected];
            if (input.cursorPosition < input.text.length || !vault || !syncable.includes(vault.name))
                return false;
            onSync = true;
            return true;
        }
        case Qt.Key_Left:
            if (!onSync)
                return false;
            onSync = false;
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (onSync)
                sync([filtered[selected].name]);
            else
                launch(filtered[selected]);
            return true;
        }
        return false;
    }
    function move(delta) {
        error = "";
        if (delta !== 0)
            onSync = false;
        selected = Math.max(0, Math.min(filtered.length - 1, selected + delta));
        list.positionViewAtIndex(selected, ListView.Contain);
    }
    function setRepo(line) {
        let repo;
        try { repo = JSON.parse(line); } catch (e) { return null; }
        repos = Object.assign({}, repos, { [repo.name]: repo });
        return repo;
    }
    function setPending(names, value) {
        const next = Object.assign({}, pending);
        for (const name of names)
            next[name] = value;
        pending = next;
    }
    function setProgress(name, reached, failed) {
        progress = Object.assign({}, progress, { [name]: { reached: reached, failed: failed } });
    }
    function sync(names) {
        names = names.filter(name => syncable.includes(name) && !pending[name]);
        if (names.length === 0)
            return;
        error = "";
        setPending(names, true);
        for (const name of names)
            setProgress(name, 0, false);
        syncer.createObject(root, { names: names }).running = true;
    }
    function launch(vault) {
        if (!vault)
            return;
        if (!vault.id) {
            error = "Open it once in Obsidian first: Open folder as vault";
            return;
        }
        launched();
        Quickshell.execDetached([Quickshell.shellPath("vaults/vaults.sh"), "open", vault.id, vault.name]);
    }

    Process {
        id: lister
        command: [Quickshell.shellPath("vaults/vaults.sh"), "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.vaults = JSON.parse(text); } catch (e) { root.vaults = []; }
                root.loaded = true;
                root.move(0);
            }
        }
    }

    // Local state first (instant), then again after asking GitHub
    Process {
        id: checker
        property bool fetched: false
        command: [Quickshell.shellPath("vaults/vaults.sh"), fetched ? "fetch" : "status"]
        stdout: SplitParser { onRead: line => {
                // A vault that syncs reports its own state
                if (!root.pending[JSON.parse(line).name])
                    root.setRepo(line);
            } }
        onExited: {
            if (fetched)
                return;
            fetched = true;
            Qt.callLater(() => checker.running = true);
        }
    }

    Timer { // time to see the end of the line
        id: lineDelay
        interval: 1000
        onTriggered: {
            const next = {};
            for (const name in root.progress)
                if (root.pending[name])
                    next[name] = root.progress[name];
            root.progress = next;
        }
    }

    Component {
        id: syncer
        Process {
            id: job
            required property var names
            command: [Quickshell.shellPath("vaults/vaults.sh"), "sync", ...names]
            stdout: SplitParser {
                onRead: line => {
                    const message = JSON.parse(line);
                    if (message.step) {
                        root.setProgress(message.name, root.steps.findIndex(x => x.id === message.step), false);
                        return;
                    }
                    const failed = message.state === "error";
                    root.setRepo(line);
                    root.setProgress(message.name, failed ? root.progress[message.name].reached : root.steps.length, failed);
                    root.setPending([message.name], false);
                    lineDelay.restart();
                }
            }
            onExited: {
                root.setPending(names, false);
                lineDelay.restart();
                job.destroy();
            }
        }
    }

    ListView {
        id: list
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.filtered
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            width: list.width
            height: root.rowHeight
            color: root.selected === index ? Style.selection : "transparent"
            Label {
                anchors.left: parent.left
                anchors.leftMargin: root.px(12)
                anchors.right: track.visible ? track.left : note.left
                anchors.rightMargin: root.px(10)
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.name
                font.pixelSize: root.px(14)
                elide: Text.ElideRight
                opacity: row.modelData.id ? 1 : 0.5
            }
            Label {
                id: note
                anchors.right: syncOne.left
                anchors.rightMargin: root.px(4)
                anchors.verticalCenter: parent.verticalCenter
                visible: !track.visible
                text: row.modelData.id ? "" : "never opened"
                font.pixelSize: root.px(12)
                opacity: 0.5
            }
            Rectangle { // becomes the sync button on the selected row, unless synced
                id: dot
                readonly property var repo: root.repos[row.modelData.name] ?? null
                anchors.centerIn: syncOne
                width: root.px(7)
                height: width
                radius: width / 2
                visible: repo !== null && !track.visible && !syncOne.visible
                color: !repo ? "transparent"
                    : repo.state === "synced" ? root.syncedColor
                    : repo.state === "unsynced" ? root.unsyncedColor : Style.error
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: {
                    root.selected = row.index;
                    root.onSync = false;
                }
                onClicked: root.launch(row.modelData)
            }
            Rectangle {
                id: syncOne
                anchors.right: parent.right
                anchors.rightMargin: root.px(8)
                anchors.verticalCenter: parent.verticalCenter
                visible: root.selected === row.index && root.syncable.includes(row.modelData.name) && !track.visible
                width: root.px(28)
                height: width
                radius: width / 2
                color: root.onSync ? Style.field : "transparent"
                Label {
                    anchors.centerIn: parent
                    text: "\uf021"
                    color: dot.color
                    font.family: Style.iconFamily
                    font.pixelSize: root.px(14)
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: {
                        root.selected = row.index;
                        root.onSync = true;
                    }
                    onClicked: root.sync([row.modelData.name])
                }
            }
            Item { // same line as the quick note (Note.qml): full dot = done, pulsing = in progress
                id: track
                readonly property var sync: root.progress[row.modelData.name] ?? null
                readonly property int reached: sync ? sync.reached : 0
                readonly property bool failed: sync !== null && sync.failed
                readonly property int stopWidth: root.px(38)
                readonly property real gap: (width - stopWidth) / (root.steps.length - 1)
                anchors.right: parent.right
                anchors.rightMargin: root.px(4)
                anchors.verticalCenter: parent.verticalCenter
                visible: sync !== null
                width: root.px(140)
                height: root.px(26)
                MouseArea { anchors.fill: parent } // a second click does not open the vault
                Rectangle {
                    x: track.stopWidth / 2; y: root.px(4) - 1
                    width: track.width - track.stopWidth
                    height: 2
                    color: Style.field
                }
                Rectangle {
                    x: track.stopWidth / 2; y: root.px(4) - 1
                    width: track.gap * Math.min(track.reached, root.steps.length - 1)
                    height: 2
                    color: Style.primary
                    Behavior on width {
                        enabled: track.reached > 0
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }
                }
                Repeater {
                    model: root.steps
                    Item {
                        id: stop
                        required property var modelData
                        required property int index
                        readonly property bool current: index === track.reached
                        readonly property bool failed: current && track.failed
                        x: track.gap * index
                        width: track.stopWidth
                        height: parent.height
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: root.px(8); height: width; radius: width / 2
                            color: stop.failed ? Style.error : stop.index < track.reached ? Style.primary : Style.surface
                            border.color: stop.failed ? Style.error : Style.primary
                            border.width: stop.current ? 2 : 1
                            SequentialAnimation on scale {
                                running: stop.current && track.visible && !track.failed && root.shown
                                loops: Animation.Infinite
                                alwaysRunToEnd: true
                                NumberAnimation { to: 1.35; duration: 350; easing.type: Easing.InOutQuad }
                                NumberAnimation { to: 1; duration: 350; easing.type: Easing.InOutQuad }
                            }
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            text: stop.modelData.text
                            color: stop.failed ? Style.error : Style.on_surface
                            font.pixelSize: root.px(9)
                            opacity: stop.index <= track.reached ? 1 : 0.5
                        }
                    }
                }
            }
        }
        Label {
            visible: root.loaded && root.filtered.length === 0
            anchors.centerIn: parent
            opacity: 0.7
            font.pixelSize: root.px(15)
            text: root.query ? "No match" : "No vault in ~/Work/Obsidian"
        }
    }
}
