// Briefly shows the workspace number in the center of the active screen.
// Not a sliding panel: opens by itself at every workspace change.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../shared"

Scope {
    id: root

    // @config Panels: Workspace OSD
    // Settings
    readonly property int displayMs: 600
    readonly property int fadeMs: 150
    readonly property int boxSize: 200

    property bool ready: false
    property bool shown: false
    property string label: ""
    property string screenName: ""

    // Last workspace seen on each screen: moving the mouse from one screen to
    // the other does not change what they display, so it shows nothing
    property var lastSeen: ({})

    function init() {
        for (const m of Hyprland.monitors.values)
            if (m.activeWorkspace)
                lastSeen[m.name] = m.activeWorkspace.id;
        ready = true;
    }

    function show() {
        const ws = Hyprland.focusedWorkspace;
        if (!ready || !ws || !ws.monitor)
            return;
        if (lastSeen[ws.monitor.name] === ws.id)
            return;
        lastSeen[ws.monitor.name] = ws.id;
        label = ws.name;
        screenName = ws.monitor.name;
        shown = true;
        hideTimer.restart();
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "workspacev2")
                Qt.callLater(root.show);
        }
    }

    Timer { id: hideTimer; interval: root.displayMs; onTriggered: root.shown = false }
    // Nothing at startup: wait until the initial state is loaded
    Timer { interval: 1000; running: true; onTriggered: root.init() }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            readonly property bool active: root.shown && root.screenName === modelData.name

            screen: modelData
            visible: active || box.opacity > 0
            color: "transparent"
            implicitWidth: root.boxSize
            implicitHeight: root.boxSize
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.namespace: "workspace-osd"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {} // clicks go through

            Rectangle {
                id: box
                anchors.fill: parent
                color: Qt.alpha(Style.surface, 0.85)
                border.color: Style.primary
                border.width: 2
                opacity: win.active ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: root.fadeMs } }

                Text {
                    anchors.fill: parent
                    anchors.margins: 16
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: root.label
                    color: Style.primary
                    font.family: Style.fontFamily
                    font.weight: Font.DemiBold
                    font.pixelSize: 120
                    fontSizeMode: Text.Fit
                }
            }
        }
    }
}
