// Config menu ("Hypr Settings" in the launcher). Slides down at the top center of the
// active screen. Each entry opens one file of settings/ in nvim.
// Also applies the settings as soon as one of these files is saved, by any editor.
//   quickshell -p ~/.config/hypr-custom-rice/panels ipc call config toggle
//
// Keys: Up/Down = move, Enter = edit, Esc = close

import QtQuick
import Quickshell
import Quickshell.Io
import "../shared"

Scope {
    id: root

    // Settings
    readonly property int panelWidth: 560
    readonly property int rowHeight: 56

    // file: settings/<file>.conf
    readonly property var entries: [
        { file: "windows",    icon: 0xF05B2, title: "Windows", detail: "Gaps, borders, width, centering, opacity, blur, shadow" },
        { file: "colors",     icon: 0xF03D8, title: "Colors", detail: "Main color, background, text, errors" },
        { file: "animations", icon: 0xF0E4E, title: "Animations", detail: "On or off, speed, style of the windows and workspaces" },
        { file: "mouse",      icon: 0xF037D, title: "Mouse and touchpad", detail: "Pointer speed, focus, scrolling, wheel" },
        { file: "power",      icon: 0xF0594, title: "Power and night light", detail: "Lock, screen off, suspend, battery alerts, night light" },
        { file: "terminal",   icon: 0xF018D, title: "Terminal", detail: "Font, size, opacity, margin, history" },
        { file: "panels",     icon: 0xF056E, title: "Panels", detail: "Font, darkness, speed, launcher, notifications, Pomodoro" },
        { file: "apps",       icon: 0xF003B, title: "Apps", detail: "Terminal, browser and file manager of the shortcuts" },
        { file: "special-workspaces", icon: 0xF0328, title: "Special workspaces", detail: "Apps with their own drawer: key, class, command" }
    ]

    readonly property string folder: Quickshell.env("HOME") + "/.config/hypr-custom-rice/settings/"

    property bool shown: false
    property int selected: 0

    function open() {
        win.toFocusedScreen();
        selected = 0;
        shown = true;
        box.forceActiveFocus();
    }
    function close() { shown = false; }
    function edit(index) {
        close();
        Quickshell.execDetached(["kitty", "-e", "nvim", "--", folder + entries[index].file + ".conf"]);
    }

    // A file is saved: apply.py checks it and gives the values to every program.
    // A wrong value: nothing changes, and a notification says which one.
    Instantiator {
        model: root.entries
        delegate: FileView {
            required property var modelData
            path: root.folder + modelData.file + ".conf"
            watchChanges: true
            onFileChanged: applySoon.restart()
        }
    }
    Timer {
        id: applySoon
        interval: 50 // an editor writes in several steps
        onTriggered: apply.running ? restart() : apply.running = true
    }
    Process {
        id: apply
        command: [root.folder + "apply.py"]
        stderr: StdioCollector { id: problems }
        onExited: code => {
            if (code !== 0)
                Quickshell.execDetached(["notify-send", "-a", "Settings", "-i", "dialog-warning",
                    "Settings not applied", problems.text.trim()]);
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
        boxHeight: box.implicitHeight + 40

        Column {
            id: box
            x: 20; y: 20
            width: parent.width - 40
            spacing: 14
            focus: true
            Keys.onPressed: event => {
                const last = root.entries.length - 1;
                switch (event.key) {
                case Qt.Key_Up: root.selected = root.selected > 0 ? root.selected - 1 : last; break;
                case Qt.Key_Down: root.selected = root.selected < last ? root.selected + 1 : 0; break;
                case Qt.Key_Return:
                case Qt.Key_Enter: root.edit(root.selected); break;
                case Qt.Key_Escape: root.close(); break;
                default: return;
                }
                event.accepted = true;
            }

            Label {
                text: "SETTINGS"
                font.weight: Font.DemiBold
                font.letterSpacing: 1.5
            }

            Column {
                width: parent.width
                spacing: 4

                Repeater {
                    model: root.entries

                    Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        width: parent.width
                        height: root.rowHeight
                        color: index === root.selected ? Style.selection : Style.field

                        Label {
                            id: icon
                            x: 14
                            width: 26
                            anchors.verticalCenter: parent.verticalCenter
                            text: String.fromCodePoint(row.modelData.icon)
                            color: Style.primary
                            font.family: Style.iconFamily
                            font.pixelSize: 20
                        }
                        Column {
                            anchors.left: icon.right
                            anchors.leftMargin: 12
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Label {
                                text: row.modelData.title
                                font.weight: Font.DemiBold
                            }
                            Label {
                                width: parent.width
                                text: row.modelData.detail
                                elide: Text.ElideRight
                                font.pixelSize: 13
                                opacity: 0.7
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: root.selected = row.index
                            onClicked: root.edit(row.index)
                        }
                    }
                }
            }

            Label {
                width: parent.width
                text: "↑ ↓: move   ·   Enter: edit in nvim   ·   Esc: close"
                font.pixelSize: 13
                opacity: 0.6
            }
        }
    }
}
