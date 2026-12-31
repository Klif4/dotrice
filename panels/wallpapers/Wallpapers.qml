// Wallpaper selector (SUPER + W). Slides down from the top center of the
// active screen.
// Toggle:
//   quickshell -p ~/.config/panels ipc call wallpaper toggle
//
// Keys: arrows = move, Enter = apply (the panel stays open),
//       Up from the first row = options and buttons, Esc = back / close

import QtQuick
import Quickshell
import Quickshell.Io
import "../shared"

Scope {
    id: root

    // @config Panels: Wallpapers
    // Settings
    readonly property int panelWidth: 1008
    readonly property int columns: 4
    readonly property int maxRows: 3

    property bool shown: false
    property string page: "images" // images | effects
    property int selected: 0
    property int zone: -1 // -1 = grid, 0 = buttons, 1 and more = advanced options
    property int col: 0   // position in the buttons or in an option
    property string error: ""

    // Written by wall.sh
    readonly property string stateFolder: Quickshell.env("HOME") + "/.local/state/hypr-custom/wallpaper"
    property var images: []  // full paths
    property var effects: []
    readonly property string current: currentFile.text().trim()
    readonly property string effect: effectFile.text().trim() || "off"

    readonly property var items: page === "effects" ? effects : images
    readonly property var buttons: page === "effects" ? [
        { id: "back", text: "Back" }
    ] : [
        { id: "random", text: "Random" },
        { id: "effects", text: "Effect: " + effect },
        { id: "advanced", text: (advanced ? "Hide" : "Show") + " advanced options" }
    ]

    // Advanced options. Folder and transition are saved; the others only apply
    // while the options are shown
    property bool advanced: false
    property string screenName: "All"
    property string position: "center"
    property bool lockScreen: true // also change the pictures of the lock screen
    readonly property var options: !advanced || page !== "images" ? [] : [
        { id: "folder", title: "Folder", values: [], current: "" },
        { id: "transition", title: "Transition", current: transitionFile.text().trim() || "simple",
          values: ["simple", "left", "right", "top", "bottom", "center", "any", "random", "none"] },
        { id: "screen", title: "Screen", current: screenName,
          values: ["All", ...Quickshell.screens.map(x => x.name)] },
        { id: "position", title: "Position", current: position,
          values: ["center", "top-left", "top", "top-right", "left", "right", "bottom-left", "bottom", "bottom-right"] },
        { id: "lock", title: "Lock screen", current: lockScreen ? "On" : "Off", values: ["On", "Off"] }
    ]
    function setAdvanced(on) {
        advanced = on;
        screenName = "All";
        position = "center";
        lockScreen = true;
    }
    function applyOptions() {
        if (!advanced)
            return [];
        return [...(screenName === "All" ? [] : ["--monitor", screenName]),
            "--crop-gravity", position, ...(lockScreen ? [] : ["--keep-lock-screen"])];
    }
    function enterZone(z) {
        zone = z;
        col = z > 0 ? Math.max(0, options[z - 1].values.indexOf(options[z - 1].current)) : 0;
    }
    function pick(option, value) {
        if (option.id === "folder") folderInput.forceActiveFocus();
        else if (option.id === "transition") save(["transition", value]);
        else if (option.id === "screen") screenName = value;
        else if (option.id === "position") position = value;
        else lockScreen = value === "On";
    }
    function save(args) {
        if (saver.running)
            return;
        error = "";
        saver.command = [Quickshell.shellPath("wallpapers/wall.sh"), ...args];
        saver.running = true;
    }

    function fileName(path) { return path.slice(path.lastIndexOf("/") + 1); }
    function fileUrl(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/"); }

    function open() {
        win.toFocusedScreen();
        error = "";
        lister.running = true;
        effectLister.running = true;
        currentFile.reload();
        effectFile.reload();
        folderFile.reload();
        transitionFile.reload();
        setAdvanced(false);
        go("images");
        shown = true;
        keys.forceActiveFocus();
    }
    function close() { shown = false; }
    function go(name) {
        page = name;
        zone = -1;
        selected = Math.max(0, items.indexOf(name === "effects" ? effect : current));
        grid.positionViewAtIndex(selected, GridView.Contain);
    }
    function move(delta) {
        const next = selected + delta;
        if (next < 0 && delta < -1) { // above the first row
            enterZone(options.length);
            return;
        }
        // Down to a shorter last row: its last item
        if (next >= items.length && delta > 1
                && Math.floor(selected / columns) === Math.floor((items.length - 1) / columns))
            return;
        selected = Math.max(0, Math.min(items.length - 1, next));
        grid.positionViewAtIndex(selected, GridView.Contain);
    }
    function run(args) {
        if (worker.running)
            return;
        error = "";
        worker.command = [Quickshell.shellPath("wallpapers/wall.sh"), ...args];
        worker.running = true;
    }
    function choose(item) {
        if (item)
            run(page === "effects" ? ["effect", item] : ["apply", item, ...applyOptions()]);
    }
    function press(id) {
        if (id === "random") run(["random", ...applyOptions()]);
        else if (id === "effects") go("effects");
        else if (id === "back") go("images");
        else setAdvanced(!advanced);
    }

    IpcHandler {
        target: "wallpaper"
        function toggle(): void { root.shown ? root.close() : root.open(); }
        function close(): void { root.close(); }
    }

    Process {
        id: lister
        command: [Quickshell.shellPath("wallpapers/wall.sh"), "list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const list = text.split("\n").filter(l => l);
                if (JSON.stringify(list) === JSON.stringify(root.images))
                    return; // keeps the thumbnails
                root.images = list;
                if (root.page === "images")
                    root.selected = Math.max(0, root.items.indexOf(root.current));
            }
        }
    }
    Process {
        id: effectLister
        command: [Quickshell.shellPath("wallpapers/wall.sh"), "effects"]
        stdout: StdioCollector { onStreamFinished: root.effects = text.split("\n").filter(l => l) }
    }
    Process {
        id: worker
        onExited: code => {
            if (code !== 0)
                root.error = "Could not apply it";
            currentFile.reload();
            effectFile.reload();
        }
    }
    Process {
        id: saver
        onExited: code => {
            if (code !== 0)
                root.error = command[1] === "folder" ? "This folder does not exist" : "Could not save it";
            folderFile.reload();
            transitionFile.reload();
            lister.running = true;
        }
    }
    FileView {
        id: folderFile
        path: root.stateFolder + "/folder"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
    }
    FileView {
        id: transitionFile
        path: root.stateFolder + "/transition"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
    }
    FileView {
        id: currentFile
        path: root.stateFolder + "/current"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
    }
    FileView {
        id: effectFile
        path: root.stateFolder + "/effect"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
    }

    SlidePanel {
        id: win
        layerName: "wallpaper-panel"
        shown: root.shown
        onDismissed: root.close()
        centered: true
        implicitWidth: root.panelWidth
        implicitHeight: root.maxRows * grid.imageHeight + 420 // fixed: only the box changes size
        boxHeight: content.implicitHeight + 40

        Item {
            id: box
            anchors.fill: parent

            // Folder field, over the first advanced option
            TextInput {
                id: folderInput
                z: 1
                visible: root.options.length > 0
                x: content.x + 124 + 12
                y: content.y + optionList.y
                width: content.width - 124 - 24
                height: 36
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                color: Style.on_surface
                selectionColor: Style.primary
                selectedTextColor: Style.on_primary
                font.family: Style.fontFamily
                font.pixelSize: 14
                text: folderFile.text().trim()
                onVisibleChanged: if (visible) text = folderFile.text().trim(); else keys.forceActiveFocus()
                onActiveFocusChanged: if (activeFocus) root.zone = 1
                onAccepted: {
                    root.save(["folder", text.trim()]);
                    keys.forceActiveFocus();
                }
                Keys.onEscapePressed: {
                    text = folderFile.text().trim();
                    keys.forceActiveFocus();
                }
            }

            Column {
                id: content
                x: 20; y: 20
                width: parent.width - 40
                spacing: 14

                Item { // title, status, buttons
                    id: keys // has the keyboard, except while the folder is edited
                    width: parent.width
                    height: 44
                    focus: true
                    Keys.onPressed: event => {
                        const above = root.zone >= 0; // buttons or options
                        const option = root.zone > 0 ? root.options[root.zone - 1] : null;
                        switch (event.key) {
                        case Qt.Key_Left:
                            if (above) root.col = Math.max(0, root.col - 1);
                            else root.move(-1);
                            break;
                        case Qt.Key_Right:
                            if (above) root.col = Math.max(0, Math.min((option ? option.values : root.buttons).length - 1, root.col + 1));
                            else root.move(1);
                            break;
                        case Qt.Key_Up:
                            if (!above) root.move(-root.columns);
                            else if (root.zone > 0) root.enterZone(root.zone - 1);
                            break;
                        case Qt.Key_Down:
                            if (above && root.zone < root.options.length) root.enterZone(root.zone + 1);
                            else if (above) root.zone = -1;
                            else root.move(root.columns);
                            break;
                        case Qt.Key_Return:
                        case Qt.Key_Enter:
                            if (event.isAutoRepeat) break;
                            if (option) root.pick(option, option.values[root.col]);
                            else if (above) root.press(root.buttons[root.col].id);
                            else root.choose(root.items[root.selected]);
                            break;
                        case Qt.Key_Escape:
                            if (root.page === "effects") root.go("images");
                            else root.close();
                            break;
                        default: return;
                        }
                        event.accepted = true;
                    }
                    Label {
                        id: title
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.page === "effects" ? "EFFECTS" : "WALLPAPERS"
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.5
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: title.right
                        anchors.leftMargin: 16
                        color: root.error ? Style.error : Style.on_surface
                        text: root.error || (worker.running ? "Applying…" : "")
                    }
                    Row {
                        id: chips
                        anchors.right: parent.right
                        spacing: 8
                        Repeater {
                            model: root.buttons
                            Rectangle {
                                id: chip
                                required property var modelData
                                required property int index
                                width: chipLabel.implicitWidth + 32
                                height: 44
                                color: root.zone === 0 && root.col === index ? Style.selection
                                    : Style.field
                                Label {
                                    id: chipLabel
                                    anchors.centerIn: parent
                                    text: chip.modelData.text
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPositionChanged: { root.zone = 0; root.col = chip.index; }
                                    onExited: root.zone = -1
                                    onClicked: root.press(chip.modelData.id)
                                }
                            }
                        }
                    }
                }

                Column {
                    id: optionList
                    visible: root.options.length > 0
                    width: parent.width
                    spacing: 6
                    Repeater {
                        // The rows stay the same objects when a value changes
                        model: root.options.length
                        Item {
                            id: line
                            required property int index
                            readonly property var option: root.options[index] ?? { id: "", title: "", values: [], current: "" }
                            width: parent.width
                            height: 36
                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                text: line.option.title
                                font.weight: Font.DemiBold
                            }
                            Rectangle { // folder: text field
                                visible: line.option.id === "folder"
                                x: 124
                                width: parent.width - x
                                height: parent.height
                                color: root.zone === line.index + 1 && !folderInput.activeFocus
                                    ? Style.selection : Style.field
                                border.color: Style.outline
                                border.width: visible && folderInput.activeFocus ? 1 : 0
                            }
                            Row {
                                x: 124
                                spacing: 6
                                Repeater {
                                    model: line.option.values
                                    Rectangle {
                                        id: value
                                        required property string modelData
                                        required property int index
                                        readonly property bool chosen: line.option.current === modelData
                                        width: valueRow.implicitWidth + 24
                                        height: 36
                                        color: root.zone === line.index + 1 && root.col === index
                                            ? Style.selection : Style.field
                                        Row {
                                            id: valueRow
                                            anchors.centerIn: parent
                                            spacing: 7
                                            Rectangle {
                                                visible: value.chosen
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 8; height: 8; radius: 4
                                                color: Style.primary
                                            }
                                            Label {
                                                text: value.modelData
                                                font.pixelSize: 14
                                                font.weight: value.chosen ? Font.DemiBold : Font.Normal
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onPositionChanged: { root.zone = line.index + 1; root.col = value.index; }
                                            onClicked: root.pick(line.option, value.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                GridView {
                    id: grid
                    readonly property bool images: root.page === "images"
                    readonly property int imageHeight: Math.round((cellWidth - 16) * 9 / 16) + 42
                    width: parent.width
                    height: Math.min(Math.ceil(count / root.columns), images ? root.maxRows : 10) * cellHeight
                    visible: count > 0
                    cellWidth: Math.floor(width / root.columns)
                    cellHeight: images ? imageHeight : 46
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    cacheBuffer: 2000
                    model: root.items

                    delegate: Rectangle {
                        id: cell
                        required property string modelData
                        required property int index
                        readonly property bool active: modelData === (grid.images ? root.current : root.effect)
                        width: grid.cellWidth
                        height: grid.cellHeight
                        color: root.zone < 0 && root.selected === index ? Style.selection : "transparent"

                        Rectangle {
                            visible: grid.images
                            x: 8; y: 8
                            width: parent.width - 16
                            height: parent.height - 42
                            color: Style.field
                            Image {
                                anchors.fill: parent
                                source: grid.images ? root.fileUrl(cell.modelData) : ""
                                sourceSize.width: 480
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }
                        Rectangle { // current one
                            id: dot
                            visible: cell.active
                            x: 10
                            anchors.verticalCenter: name.verticalCenter
                            width: 8; height: 8; radius: 4
                            color: Style.primary
                        }
                        Label {
                            id: name
                            x: cell.active ? 26 : 10
                            y: grid.images ? parent.height - 27 : (parent.height - height) / 2
                            width: parent.width - x - 10
                            text: grid.images ? root.fileName(cell.modelData).replace(/\.[^.]+$/, "") : cell.modelData
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            font.pixelSize: grid.images ? 13 : 15
                            font.weight: cell.active ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: {
                                root.zone = -1;
                                root.selected = cell.index;
                            }
                            onClicked: root.choose(cell.modelData)
                        }
                    }
                }

                Label {
                    visible: root.items.length === 0
                    opacity: 0.7
                    text: "No image in the wallpaper folder"
                }
            }
        }
    }
}
