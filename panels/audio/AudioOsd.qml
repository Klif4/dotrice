// Briefly shows the volume when it changes, and the new state when the microphone or
// the sound is muted or unmuted.
// Not a sliding panel: follows PipeWire, so it opens whatever changed the state
// (keyboard and its wheel, control center, another program).

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import "../shared"

Scope {
    id: root

    // @config Panels: Volume OSD
    // Settings
    readonly property int displayMs: 1200
    readonly property int fadeMs: 150
    readonly property int bottomGap: 120 // space with the bottom of the screen

    property var sinkNode: Pipewire.defaultAudioSink
    property var sourceNode: Pipewire.defaultAudioSource

    property bool shown: false
    property bool muted: false
    property bool volumeMode: false // volume bar instead of the text
    property real volume: 0
    property string label: ""
    property int icon: 0xF036C
    property var screen: null

    function show(isMic, isMuted) {
        volumeMode = false;
        muted = isMuted;
        label = (isMic ? "Microphone " : "Sound ") + (isMuted ? "muted" : "on");
        icon = isMic ? (isMuted ? 0xF036D : 0xF036C) : (isMuted ? 0xF0581 : 0xF057E);
        open();
    }

    function showVolume(value, isMuted) {
        volumeMode = true;
        muted = isMuted;
        volume = value;
        icon = isMuted ? 0xF0581 : 0xF057E;
        open();
    }

    function open() {
        screen = Style.focusedScreen();
        shown = true;
        hideTimer.restart();
    }

    // The state is only readable on tracked nodes
    PwObjectTracker { objects: [root.sinkNode, root.sourceNode] }

    component Watcher: QtObject {
        id: watcher
        required property var node
        required property bool isMic
        // undefined: not known yet
        readonly property var state: node && node.ready && node.audio ? node.audio.muted : undefined
        // Not for the microphone: calls adjust its volume by themselves
        readonly property var volume: !isMic && state !== undefined ? node.audio.volume : undefined
        property var lastNode: null
        property var lastVolume: undefined
        property var lastState: undefined

        // Nothing at startup or when the device changes: only a change on the same device counts
        function check() {
            if (state === undefined)
                return;
            const same = node === lastNode;
            const changed = same && state !== lastState;
            const volumeChanged = same && volume !== undefined && Math.abs(volume - lastVolume) > 0.001;
            lastNode = node;
            lastState = state;
            lastVolume = volume;
            if (changed)
                root.show(isMic, state);
            else if (volumeChanged)
                root.showVolume(volume, state);
        }
        onStateChanged: Qt.callLater(check)
        onVolumeChanged: Qt.callLater(check)
        onNodeChanged: Qt.callLater(check)
        Component.onCompleted: check()
    }

    Watcher { node: root.sinkNode; isMic: false }
    Watcher { node: root.sourceNode; isMic: true }

    Timer { id: hideTimer; interval: root.displayMs; onTriggered: root.shown = false }

    PanelWindow {
        id: win
        readonly property color accent: root.muted ? Style.error : Style.primary

        screen: root.screen
        visible: root.shown || box.opacity > 0
        color: "transparent"
        implicitWidth: row.implicitWidth + 48
        implicitHeight: 72
        anchors.bottom: true
        margins.bottom: root.bottomGap
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.namespace: "audio-osd"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {} // clicks go through

        Rectangle {
            id: box
            anchors.fill: parent
            color: Qt.alpha(Style.surface, 0.85)
            border.color: win.accent
            border.width: 2
            opacity: root.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.fadeMs } }

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 16

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(root.icon)
                    color: win.accent
                    font.family: Style.iconFamily
                    font.pixelSize: 32
                }
                Rectangle {
                    visible: root.volumeMode
                    anchors.verticalCenter: parent.verticalCenter
                    width: 200
                    height: 8
                    color: Qt.alpha(win.accent, 0.25)
                    Rectangle {
                        width: parent.width * Math.min(1, root.volume)
                        height: parent.height
                        color: win.accent
                    }
                }
                Label {
                    visible: root.volumeMode
                    anchors.verticalCenter: parent.verticalCenter
                    width: 64 // fixed: the box does not move between 9 % and 100 %
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(root.volume * 100) + " %"
                    color: win.accent
                    font.weight: Font.DemiBold
                    font.pixelSize: 22
                }
                Label {
                    visible: !root.volumeMode
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.label
                    color: win.accent
                    font.weight: Font.DemiBold
                    font.pixelSize: 22
                }
            }
        }
    }
}
