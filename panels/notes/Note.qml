// Quick note (SUPER + N). Slides down at the top center of the active screen.
// Saved as a new file in the inbox of the Obsidian vault, named after its title
// (without one: after the first line of the text).
// A card then confirms it and follows the sync of the vault with GitHub
// (note-sync.sh); the panel closes once done. Closing it earlier does not stop
// the sync.
//   quickshell -p ~/.config/panels ipc call note toggle
//
// Keys: Enter = from the title to the text, then save, Shift + Enter = new line,
//       Tab / Shift + Tab = text / title, Esc = close (the note is kept for the
//       next opening, until the panels restart)
// On the card: typing = another note, Left / Right + Enter = buttons after a failure

import QtQuick
import Quickshell
import Quickshell.Io
import "../shared"

Scope {
    id: root

    // @config Panels: Quick note
    // Settings
    readonly property string inbox: Quickshell.env("HOME") + "/Work/Obsidian/second-brain/0 - Inbox"
    readonly property int panelWidth: 560
    readonly property int minTextHeight: 110
    readonly property int maxTextHeight: 360 // a longer note scrolls
    readonly property int maxTitle: 60 // characters in the file name

    property bool shown: false
    property string error: ""

    // Sync with GitHub: commit | pull | push | ok | error, empty = unknown
    property string step: ""
    property string syncError: ""
    property real stepTime: 0
    property string syncId: "" // the last sync started here
    property int reached: 0 // index in steps
    readonly property var steps: [
        { id: "commit", text: "Commit" }, { id: "pull", text: "Pull" }, { id: "push", text: "Push" }
    ]

    // Card shown instead of the fields once a note is saved
    property bool card: false
    property string savedName: ""
    property int button: 0
    readonly property var buttons: ["Retry", "Close"] // after a failure
    readonly property bool syncing: ["commit", "pull", "push"].includes(step)
    readonly property bool empty: title.text === "" && editor.text === ""
    readonly property string syncText: ({
        commit: "Committing…",
        pull: "Getting changes from GitHub…",
        push: "Pushing to GitHub…",
        ok: "Synced at " + Qt.formatDateTime(new Date(stepTime), "HH:mm"),
        error: "Not synced"
    })[step] ?? ""

    function open() {
        win.toFocusedScreen();
        error = "";
        card = false;
        if (syncing && Date.now() - stepTime > 300000)
            step = ""; // cut short, by a shutdown for example
        shown = true;
        (title.text !== "" || editor.text !== "" ? editor : title).forceActiveFocus();
    }
    function close() {
        shown = false;
        closeLater.stop();
    }
    function sync() {
        syncId = String(Date.now());
        syncError = "";
        stepTime = Date.now();
        step = "commit";
        reached = 0;
        button = 0;
        closeLater.stop();
        // Detached: goes to the end even if the panels restart
        Quickshell.execDetached([Quickshell.shellPath("notes/note-sync.sh"), inbox, syncId]);
    }
    function press(index) {
        if (index === 0)
            sync();
        else
            close();
    }
    onEmptyChanged: if (!empty) card = false // another note is started
    Timer { // time to read "Synced"
        id: closeLater
        interval: 1500
        onTriggered: if (root.card) root.close()
    }
    FileView { // written by note-sync.sh
        id: state
        path: Quickshell.env("HOME") + "/.local/state/panels/note-sync"
        watchChanges: true
        printErrors: false // no file before the first sync
        onFileChanged: reload()
        onLoaded: {
            const lines = text().split("\n");
            const [id, step, time, last] = lines[0].split(" ");
            if (!time || (root.syncId !== "" && id !== root.syncId))
                return; // being written, or an older sync
            // Never backwards: a new try starts again from the commit
            root.reached = step === "ok" ? root.steps.length
                : Math.max(step === "error" ? 0 : root.reached, root.steps.findIndex(x => x.id === (last ?? step)));
            root.step = step;
            root.stepTime = Number(time) * 1000;
            root.syncError = lines.slice(1).join("\n").trim();
            if (step === "ok" && root.card && root.shown)
                closeLater.restart();
        }
    }

    // Without what Obsidian refuses in a file name
    function fileName(text) {
        const line = text.replace(/[\\\/:*?"<>|#^\[\]\x00-\x1f]/g, " ")
            .replace(/\s+/g, " ").replace(/^[\s.]+/, "");
        return Array.from(line).slice(0, maxTitle).join("").trim()
            || "Note " + Qt.formatDateTime(new Date(), "yyyy-MM-dd HH-mm-ss");
    }
    function save() {
        const text = editor.text.trim();
        if (writer.running)
            return;
        if (text === "" && title.text.trim() === "") {
            close();
            return;
        }
        error = "";
        writer.command = [Quickshell.shellPath("notes/note.sh"), inbox,
            fileName(title.text.trim() || text.split("\n")[0]), text];
        writer.running = true;
    }

    Process {
        id: writer
        stdout: StdioCollector { id: written }
        stderr: StdioCollector { id: problem }
        onExited: code => {
            if (code === 0) {
                root.savedName = written.text.trim().split("/").pop().replace(/\.md$/, "");
                title.clear();
                editor.clear();
                title.forceActiveFocus();
                root.card = true;
                root.sync();
            } else { // the text stays in the panel
                root.error = problem.text.trim() || "The note could not be saved";
            }
        }
    }

    IpcHandler {
        target: "note"
        function toggle(): void { root.shown ? root.close() : root.open(); }
        function close(): void { root.close(); }
    }

    SlidePanel {
        id: win
        layerName: "note-panel"
        shown: root.shown
        onDismissed: root.close()
        centered: true
        animateHeight: true
        implicitWidth: root.panelWidth
        implicitHeight: root.maxTextHeight + 240 + win.topGap
        boxHeight: (root.card ? saved : content).implicitHeight + 40

        Column {
            id: content
            x: 20; y: 20
            width: parent.width - 40
            spacing: 16
            // Only transparent under the card: the title keeps the keyboard, so that
            // typing starts another note
            opacity: root.card ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 150 } }

            Item {
                width: parent.width
                height: 20
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "QUICK NOTE"
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.5
                }
                Row { // state of the sync
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.step !== ""
                    spacing: 8
                    Label {
                        id: syncIcon
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.syncing ? "\uf021" : root.step === "ok" ? "\uf00c" : "\uf071"
                        color: root.step === "error" ? Style.error : Style.primary
                        font.family: Style.iconFamily
                        font.pixelSize: 13
                        RotationAnimation on rotation {
                            running: root.syncing && root.shown
                            from: 0; to: 360
                            duration: 1000
                            loops: Animation.Infinite
                            onStopped: syncIcon.rotation = 0
                        }
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.syncText
                        color: root.step === "error" ? Style.error : Style.on_surface
                        font.pixelSize: 13
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 44
                color: Style.field

                TextInput {
                    id: title
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    focus: true
                    readOnly: writer.running
                    selectByMouse: true
                    color: Style.on_surface
                    selectionColor: Style.primary
                    selectedTextColor: Style.on_primary
                    font.family: Style.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    Keys.onPressed: event => {
                        if (root.card) {
                            const failed = root.step === "error";
                            switch (event.key) {
                            case Qt.Key_Left: root.button = 0; break;
                            case Qt.Key_Right: root.button = 1; break;
                            case Qt.Key_Tab: root.button = 1 - root.button; break;
                            case Qt.Key_Return:
                            case Qt.Key_Enter:
                                if (!event.isAutoRepeat)
                                    failed ? root.press(root.button) : root.close();
                                break;
                            case Qt.Key_Escape: root.close(); break;
                            default: return;
                            }
                            event.accepted = true;
                            return;
                        }
                        switch (event.key) {
                        case Qt.Key_Return:
                        case Qt.Key_Enter:
                        case Qt.Key_Tab:
                        case Qt.Key_Down: if (!event.isAutoRepeat) editor.forceActiveFocus(); break;
                        case Qt.Key_Escape: root.close(); break;
                        default: return;
                        }
                        event.accepted = true;
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: title.text === "" && title.preeditText === ""
                        text: "Title"
                        font.pixelSize: 16
                        opacity: 0.5
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: view.height + 24
                color: Style.field

                Flickable {
                    id: view
                    x: 12; y: 12
                    width: parent.width - 24
                    height: Math.max(root.minTextHeight, Math.min(root.maxTextHeight, editor.implicitHeight))
                    contentWidth: width
                    contentHeight: editor.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    // Keeps the cursor in sight
                    function follow() {
                        const r = editor.cursorRectangle;
                        if (r.y < contentY)
                            contentY = r.y;
                        else if (r.y + r.height > contentY + height)
                            contentY = r.y + r.height - height;
                    }

                    TextEdit {
                        id: editor
                        width: view.width
                        height: Math.max(view.height, implicitHeight)
                        readOnly: writer.running
                        wrapMode: TextEdit.Wrap
                        textFormat: TextEdit.PlainText
                        selectByMouse: true
                        color: Style.on_surface
                        selectionColor: Style.primary
                        selectedTextColor: Style.on_primary
                        font.family: Style.fontFamily
                        font.pixelSize: 16
                        onCursorRectangleChanged: view.follow()
                        Keys.onPressed: event => {
                            switch (event.key) {
                            case Qt.Key_Return:
                            case Qt.Key_Enter:
                                if (event.modifiers & Qt.ShiftModifier)
                                    editor.insert(editor.cursorPosition, "\n");
                                else if (!event.isAutoRepeat)
                                    root.save();
                                break;
                            case Qt.Key_Backtab: title.forceActiveFocus(); break;
                            case Qt.Key_Escape: root.close(); break;
                            default: return;
                            }
                            event.accepted = true;
                        }
                        Label {
                            visible: editor.text === "" && editor.preeditText === ""
                            text: "What's on your mind?"
                            font.pixelSize: 16
                            opacity: 0.5
                        }
                    }
                }
            }

            Label {
                width: parent.width
                readonly property string message: root.error || root.syncError
                text: message || "Enter: save to inbox   ·   Shift + Enter: new line   ·   Esc: close"
                color: message ? Style.error : Style.on_surface
                font.pixelSize: 13
                maximumLineCount: 4
                elide: Text.ElideRight
                opacity: message ? 1 : 0.6
                wrapMode: Text.Wrap
            }
        }

        MouseArea { // the fields under the card are out of reach
            anchors.fill: parent
            visible: root.card
            hoverEnabled: true
        }

        Column {
            id: saved
            x: 20; y: 20
            width: parent.width - 40
            spacing: 20
            visible: opacity > 0
            opacity: root.card ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }

            Row {
                width: parent.width
                spacing: 14
                Rectangle { // the note itself is safe, whatever happens to the sync
                    id: badge
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36; height: 36; radius: 18
                    color: Style.primary
                    Label {
                        anchors.centerIn: parent
                        text: "\uf00c"
                        color: Style.on_primary
                        font.family: Style.iconFamily
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - badge.width - parent.spacing
                    spacing: 2
                    Label {
                        width: parent.width
                        text: root.savedName
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Label {
                        text: root.step === "ok" ? "Synced with GitHub"
                            : root.step === "error" ? "Saved to inbox, but not synced"
                            : "Saved to inbox"
                        color: root.step === "error" ? Style.error : Style.on_surface
                        font.pixelSize: 13
                        opacity: root.step === "error" ? 1 : 0.7
                    }
                }
            }

            Item { // one dot per step: full = done, pulsing = in progress
                id: track
                readonly property real gap: (width - 60) / (root.steps.length - 1)
                width: parent.width
                height: 34
                Rectangle {
                    x: 30; y: 5
                    width: parent.width - 60
                    height: 2
                    color: Style.field
                }
                Rectangle {
                    x: 30; y: 5
                    width: track.gap * Math.min(root.reached, root.steps.length - 1)
                    height: 2
                    color: Style.primary
                    Behavior on width {
                        enabled: root.reached > 0
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }
                }
                Repeater {
                    model: root.steps
                    Item {
                        id: stop
                        required property var modelData
                        required property int index
                        readonly property bool current: index === root.reached
                        readonly property bool failed: current && root.step === "error"
                        x: track.gap * index
                        width: 60
                        height: parent.height
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 12; height: 12; radius: 6
                            color: stop.failed ? Style.error : stop.index < root.reached ? Style.primary : Style.surface
                            border.color: stop.failed ? Style.error : Style.primary
                            border.width: stop.current ? 2 : 1
                            SequentialAnimation on scale {
                                running: stop.current && root.syncing && root.card && root.shown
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
                            font.pixelSize: 12
                            opacity: stop.index <= root.reached ? 1 : 0.5
                        }
                    }
                }
            }

            Label {
                width: parent.width
                visible: root.step === "error"
                text: root.syncError
                font.pixelSize: 13
                opacity: 0.8
                maximumLineCount: 4
                elide: Text.ElideRight
                wrapMode: Text.Wrap
            }
            Row {
                width: parent.width
                visible: root.step === "error"
                spacing: 8
                Repeater {
                    model: root.buttons
                    Rectangle {
                        id: chip
                        required property string modelData
                        required property int index
                        width: (saved.width - 8) / 2
                        height: 40
                        color: root.button === index ? Style.selection : Style.field
                        Label {
                            anchors.centerIn: parent
                            text: chip.modelData
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: root.button = chip.index
                            onClicked: root.press(chip.index)
                        }
                    }
                }
            }
        }
    }
}
