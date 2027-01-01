// Pomodoro timer (SUPER + P). Slides down at the top center of the active screen.
// Toggle, start or pause without opening it, print where it is:
//   quickshell -p ~/.config/hypr-custom-rice/panels ipc call pomodoro toggle
//   quickshell -p ~/.config/hypr-custom-rice/panels ipc call pomodoro playPause
//   quickshell -p ~/.config/hypr-custom-rice/panels ipc call pomodoro status
//
// It keeps running while the panel is closed. At the end of a focus the break
// starts by itself; the next focus waits for you.
//
// Keys: Space = start / pause, S = skip, R = reset (twice: back to the first focus),
//       Up/Down = one minute more / less, Left/Right + Enter = buttons, Esc = close

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../shared"

Scope {
    id: root

    // Settings
    readonly property int panelWidth: 420
    readonly property int ringSize: 240
    readonly property int ringWidth: 8
    readonly property int rounds: Style.settings.pomodoro_rounds // focuses before a long break
    readonly property int maxMinutes: 120
    readonly property string sound: "/usr/share/sounds/freedesktop/stereo/complete.oga"
    // Default lengths; changes made with Up/Down are remembered
    property var minutes: ({ focus: 25, short: 5, long: 15 })

    readonly property var titles: ({ focus: "Focus", short: "Short break", long: "Long break" })

    property bool shown: false
    property int button: 0

    property string phase: "focus" // focus | short | long
    property int done: 0 // focuses finished since the last long break
    property bool running: false
    property real endsAt: 0 // while running: time of the end, so that sleep changes nothing
    property real left: total // milliseconds
    readonly property real total: minutes[phase] * 60000

    readonly property bool untouched: !running && left === total
    readonly property var buttons: [
        { id: "play", text: running ? "Pause" : untouched ? "Start" : "Resume" },
        { id: "skip", text: "Skip" },
        { id: "reset", text: "Reset" }
    ]

    function open() {
        win.toFocusedScreen();
        button = 0;
        tick();
        shown = true;
        box.forceActiveFocus();
    }
    function close() { shown = false; }

    function playPause() {
        if (running) {
            left = Math.max(0, endsAt - Date.now());
            running = false;
        } else {
            endsAt = Date.now() + left;
            running = true;
        }
        save();
    }
    function tick() {
        if (!running)
            return;
        left = Math.max(0, endsAt - Date.now());
        if (left === 0)
            finish();
    }
    function finish() {
        const late = Date.now() - endsAt > 60000; // the computer was asleep or off
        const wasFocus = phase === "focus";
        next(!late);
        Quickshell.execDetached(["pw-play", sound]);
        Quickshell.execDetached(["notify-send", "-a", "Pomodoro", "-i", "alarm-symbolic",
            wasFocus ? "Focus done" : "Break over",
            wasFocus ? titles[phase] + ": " + minutes[phase] + " min" : "Ready for the next focus?"]);
    }
    // Breaks start by themselves, a focus never does
    function next(autoStart) {
        if (phase === "focus") {
            done++;
            phase = done >= rounds ? "long" : "short";
        } else {
            if (phase === "long")
                done = 0;
            phase = "focus";
        }
        left = total;
        endsAt = Date.now() + left;
        running = autoStart && phase !== "focus";
        save();
    }
    function reset() {
        if (untouched) {
            phase = "focus";
            done = 0;
        }
        running = false;
        left = total;
        save();
    }
    function adjust(delta) {
        const value = minutes[phase] + delta;
        const rest = left + delta * 60000;
        if (value < 1 || value > maxMinutes || rest <= 0)
            return;
        minutes = Object.assign({}, minutes, { [phase]: value });
        left = rest;
        endsAt += delta * 60000;
        save();
    }
    function press(id) {
        if (id === "play") playPause();
        else if (id === "skip") next(true);
        else reset();
    }
    function clock(ms) {
        const s = Math.ceil(ms / 1000);
        return String(Math.floor(s / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0");
    }

    function save() {
        state.setText(JSON.stringify({
            phase: phase, done: done, running: running, endsAt: endsAt, left: left, minutes: minutes
        }));
    }
    FileView { // found again after a restart
        id: state
        path: Quickshell.env("HOME") + "/.local/state/panels/pomodoro.json"
        printErrors: false // no file before the first use
        onLoaded: {
            try {
                const s = JSON.parse(text());
                if (!root.titles[s.phase] || !(s.left >= 0) || !(s.minutes[s.phase] > 0))
                    return;
                root.minutes = Object.assign({}, root.minutes, s.minutes);
                root.phase = s.phase;
                root.done = s.done;
                root.left = s.left;
                root.endsAt = s.endsAt;
                root.running = s.running;
                root.tick();
            } catch (e) {} // unreadable: starts from zero
        }
    }

    Timer {
        interval: root.shown ? 200 : 1000
        repeat: true
        running: root.running
        onTriggered: root.tick()
    }

    IpcHandler {
        target: "pomodoro"
        function toggle(): void { root.shown ? root.close() : root.open(); }
        function close(): void { root.close(); }
        function playPause(): void { root.playPause(); }
        function status(): string {
            return root.titles[root.phase] + " " + root.clock(root.left) + (root.running ? "" : " (paused)");
        }
    }

    SlidePanel {
        id: win
        layerName: "pomodoro-panel"
        shown: root.shown
        onDismissed: root.close()
        centered: true
        implicitWidth: root.panelWidth
        implicitHeight: win.boxHeight + win.topGap
        boxHeight: content.implicitHeight + 40

        Item {
            id: box
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                switch (event.key) {
                case Qt.Key_Up: root.adjust(1); break;
                case Qt.Key_Down: root.adjust(-1); break;
                case Qt.Key_Left: root.button = Math.max(0, root.button - 1); break;
                case Qt.Key_Right: root.button = Math.min(root.buttons.length - 1, root.button + 1); break;
                case Qt.Key_Space: if (!event.isAutoRepeat) root.playPause(); break;
                case Qt.Key_S: if (!event.isAutoRepeat) root.next(true); break;
                case Qt.Key_R: if (!event.isAutoRepeat) root.reset(); break;
                case Qt.Key_Return:
                case Qt.Key_Enter: if (!event.isAutoRepeat) root.press(root.buttons[root.button].id); break;
                case Qt.Key_Escape: root.close(); break;
                default: return;
                }
                event.accepted = true;
            }

            Column {
                id: content
                x: 20; y: 20
                width: parent.width - 40
                spacing: 20

                Item {
                    width: parent.width
                    height: 20
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "POMODORO"
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.5
                    }
                    Row { // one dot per focus: full = done, outlined = to do
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Repeater {
                            model: root.rounds
                            Rectangle {
                                required property int index
                                width: 10; height: 10; radius: 5
                                color: index < root.done ? Style.primary : "transparent"
                                border.color: Style.primary
                                border.width: 1
                                opacity: index <= root.done ? 1 : 0.5
                            }
                        }
                    }
                }

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.ringSize
                    height: root.ringSize

                    Shape { // ring: empties as time goes by
                        id: ring
                        readonly property real radius: (root.ringSize - root.ringWidth) / 2
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: Style.field
                            strokeWidth: root.ringWidth
                            fillColor: "transparent"
                            PathAngleArc {
                                centerX: root.ringSize / 2; centerY: centerX
                                radiusX: ring.radius; radiusY: radiusX
                                startAngle: 0
                                sweepAngle: 360
                            }
                        }
                        ShapePath {
                            strokeColor: Style.primary
                            strokeWidth: root.ringWidth
                            fillColor: "transparent"
                            capStyle: ShapePath.FlatCap
                            PathAngleArc {
                                centerX: root.ringSize / 2; centerY: centerX
                                radiusX: ring.radius; radiusY: radiusX
                                startAngle: -90
                                sweepAngle: 360 * Math.min(1, root.left / root.total)
                            }
                        }
                    }
                    Column {
                        anchors.centerIn: parent
                        spacing: 4
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.clock(root.left)
                            font.pixelSize: 56
                            font.weight: Font.DemiBold
                            font.features: ({ "tnum": 1 }) // digits of equal width: no jitter
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.titles[root.phase]
                            opacity: 0.8
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: root.buttons.length // the buttons stay the same objects when a text changes
                        Rectangle {
                            id: chip
                            required property int index
                            width: (content.width - 8 * (root.buttons.length - 1)) / root.buttons.length
                            height: 44
                            color: root.button === index ? Style.selection : Style.field
                            Label {
                                anchors.centerIn: parent
                                text: root.buttons[chip.index].text
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: root.button = chip.index
                                onClicked: root.press(root.buttons[chip.index].id)
                            }
                        }
                    }
                }
            }
        }
    }
}
