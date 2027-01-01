// Screenshot panel (SUPER + PRINT), on top of grimblast and hyprpicker. Slides down from the
// top center of the active screen.
// Toggle (also cancels a countdown):
//   quickshell -p ~/.config/hypr-custom-rice/panels ipc call screenshot toggle
//
// Keys: Up/Down = change row, Left/Right = change option,
//       Enter = take the screenshot, Esc = close

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../shared"

Scope {
    id: root

    // Settings
    readonly property int panelWidth: 440

    readonly property var targets: [
        { id: "area",   text: "Selection", icon: 0xF0489 },
        { id: "output", text: "Screen",    icon: 0xF0379 },
        { id: "screen", text: "All screens", icon: 0xF037A },
        { id: "color",  text: "Color",     icon: 0xF020A } // color picker: no action
    ]
    readonly property var actions: [
        { id: "copy", text: "Copy" },
        { id: "save", text: "Save" },
        { id: "copysave", text: "Copy & save" },
        { id: "edit", text: "Edit" }
    ]
    readonly property var delays: [
        { id: 0, text: "None" }, { id: 5, text: "5 s" }, { id: 10, text: "10 s" },
        { id: 20, text: "20 s" }, { id: 30, text: "30 s" }, { id: 60, text: "60 s" }
    ]

    readonly property bool picksColor: targets[target].id === "color"
    property bool shown: false
    property int row: 0        // 0 = target, 1 = action, 2 = delay
    property int target: 0
    property int action: 2     // remembered until the end of the session
    property int delay: 0
    property string editor: "" // "!name" when not installed
    property int countdown: 0
    property string error: ""

    function open() {
        win.toFocusedScreen();
        osd.screen = win.screen;
        error = "";
        row = 0;
        target = 0;
        delay = 0;
        editorCheck.running = true;
        shown = true;
        box.forceActiveFocus();
    }
    function close() { shown = false; }

    function change(delta) {
        const clamp = (v, list) => Math.max(0, Math.min(list.length - 1, v + delta));
        if (row === 0) target = clamp(target, targets);
        else if (row === 1) action = clamp(action, actions);
        else delay = clamp(delay, delays);
    }
    function take() {
        if (!picksColor && actions[action].id === "edit" && editor.startsWith("!")) {
            error = editor === "!" ? "No image editor is set" : editor.slice(1) + " is not installed: choose another action";
            return;
        }
        close();
        countdown = delays[delay].id;
        if (countdown > 0)
            ticker.start();
        else
            shoot.start();
    }

    Timer {
        id: ticker
        interval: 1000
        repeat: true
        onTriggered: {
            root.countdown--;
            if (root.countdown <= 0) {
                stop();
                shoot.start();
            }
        }
    }
    // Leaves time for the panel and the countdown to leave the screen
    Timer {
        id: shoot
        interval: Style.closeMs + 200
        onTriggered: Quickshell.execDetached([Quickshell.shellPath("capture/shot.sh")].concat(
            root.picksColor ? ["color"] : ["take", root.targets[root.target].id, root.actions[root.action].id]))
    }
    Process {
        id: editorCheck
        command: [Quickshell.shellPath("capture/shot.sh"), "editor"]
        stdout: StdioCollector { onStreamFinished: root.editor = text }
    }

    IpcHandler {
        target: "screenshot"
        function toggle(): void {
            if (ticker.running) {
                ticker.stop();
                root.countdown = 0;
            } else {
                root.shown ? root.close() : root.open();
            }
        }
        function close(): void { root.close(); }
    }

    component Title: Label {
        color: Style.primary
        font.pixelSize: 13
        font.weight: Font.DemiBold
        font.letterSpacing: 1.5
    }
    // Option: solid in the active row, lighter when chosen in another row
    component Option: Rectangle {
        id: option
        required property int rowIndex
        required property bool chosen
        readonly property bool active: chosen && root.row === rowIndex
        readonly property color ink: active ? Style.on_primary : Style.on_surface
        signal hovered
        signal clicked
        color: active ? Style.primary
            : chosen || mouse.containsMouse ? Qt.alpha(Style.primary, chosen ? Style.highlight : 0.2)
            : Style.field
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: option.hovered()
            onClicked: option.clicked()
        }
    }
    component Chips: Row {
        id: chips
        required property int rowIndex
        required property var options
        required property int current
        signal picked(int index)
        width: parent.width
        spacing: 6
        Repeater {
            model: chips.options
            Option {
                required property var modelData
                required property int index
                width: (chips.width - chips.spacing * (chips.options.length - 1)) / chips.options.length
                height: 36
                rowIndex: chips.rowIndex
                chosen: chips.current === index
                onClicked: {
                    root.row = chips.rowIndex;
                    root.error = "";
                    chips.picked(index);
                }
                Label {
                    anchors.centerIn: parent
                    text: parent.modelData.text
                    color: parent.ink
                    opacity: parent.modelData.id === "edit" && root.editor.startsWith("!") ? 0.45 : 1
                }
            }
        }
    }

    SlidePanel {
        id: win
        layerName: "screenshot-panel"
        shown: root.shown
        onDismissed: root.close()
        centered: true
        implicitWidth: root.panelWidth
        implicitHeight: 420 // fixed: only the box changes size
        boxHeight: content.implicitHeight + 32

        Item {
            id: box
            anchors.fill: parent

            focus: true
            Keys.onPressed: event => {
                root.error = "";
                switch (event.key) {
                case Qt.Key_Up: root.row = root.picksColor ? 0 : Math.max(0, root.row - 1); break;
                case Qt.Key_Down: root.row = root.picksColor ? 2 : Math.min(2, root.row + 1); break;
                case Qt.Key_Left: root.change(-1); break;
                case Qt.Key_Right: root.change(1); break;
                case Qt.Key_Return:
                case Qt.Key_Enter: root.take(); break;
                case Qt.Key_Escape: root.close(); break;
                default: return;
                }
                event.accepted = true;
            }

            Column {
                id: content
                x: 16; y: 16
                width: parent.width - 32
                spacing: 10

                Title { text: "SCREENSHOT" }
                Row {
                    id: tiles
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: root.targets
                        Option {
                            id: tile
                            required property var modelData
                            required property int index
                            width: (tiles.width - tiles.spacing * (root.targets.length - 1)) / root.targets.length
                            height: 92
                            rowIndex: 0
                            chosen: root.target === index
                            onHovered: { root.row = 0; root.target = index; }
                            onClicked: { root.row = 0; root.target = index; root.take(); }
                            Column {
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: String.fromCodePoint(tile.modelData.icon)
                                    color: tile.active ? Style.on_primary : Style.primary
                                    font.family: Style.iconFamily
                                    font.pixelSize: 32
                                }
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: tile.modelData.text
                                    color: tile.ink
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
                    }
                }

                Title { text: "THEN"; topPadding: 4; opacity: root.picksColor ? 0.35 : 1 }
                Chips {
                    rowIndex: 1
                    enabled: !root.picksColor // a color is always copied
                    opacity: enabled ? 1 : 0.35
                    options: root.actions
                    current: root.action
                    onPicked: index => root.action = index
                }
                Title { text: "DELAY"; topPadding: 4 }
                Chips {
                    rowIndex: 2
                    options: root.delays
                    current: root.delay
                    onPicked: index => root.delay = index
                }
                Label {
                    font.pixelSize: 12
                    color: root.error ? Style.error : Style.on_surface
                    opacity: root.error ? 1 : 0.6
                    text: root.error || (root.picksColor ? "Enter: pick a color, copied as #rrggbb" : "Enter: take the screenshot") + "    Esc: close"
                }
            }
        }
    }

    // Countdown at the center of the screen, like the workspace number
    PanelWindow {
        id: osd
        visible: root.countdown > 0
        color: "transparent"
        implicitWidth: 200
        implicitHeight: 200
        exclusionMode: ExclusionMode.Ignore
        mask: Region {} // clicks go through
        WlrLayershell.namespace: "screenshot-panel"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Style.surface, 0.85)
            border.color: Style.primary
            border.width: 2
            Label {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -10
                text: root.countdown
                color: Style.primary
                font.weight: Font.DemiBold
                font.pixelSize: 110
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                font.pixelSize: 12
                opacity: 0.7
                text: "Super + Print: cancel"
            }
        }
    }
}
