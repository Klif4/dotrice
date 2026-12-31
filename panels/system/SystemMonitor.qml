// System monitor (SUPER + M): temperatures, internet speed test, load, top applications.
// Slides in from the right edge of the active screen. Command:
//   quickshell -p ~/.config/panels ipc call system toggle
//
// The numbers come from system.py, which only runs while the panel is open.
// The speed test (speedtest.py) only runs after a click on Launch.
// A sleeping NVIDIA card is not woken up: its load then shows "Asleep".
//
// Keys: Up/Down = choose an application, Enter twice = stop it,
//       Tab = sort by CPU or memory, Esc = close

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../shared"

Scope {
    id: root

    // @config Panels: System monitor
    // Settings
    readonly property int panelWidth: 400
    readonly property color good: "#86d9a0"
    readonly property color warn: "#f5c76b"
    readonly property color bad: "#ff8a80"
    readonly property int warnAt: 75 // degrees and percent
    readonly property int badAt: 90
    readonly property int slowPing: 50 // milliseconds
    readonly property int badPing: 150
    readonly property int rows: 5 // same as ROWS in system.py

    readonly property var speedScales: [50, 100, 250, 500, 1000, 2500, 5000, 10000] // Mbps of a full gauge

    property bool shown: false
    property var info: null // last line of system.py
    property string sort: "cpu" // cpu | mem
    property string selected: "" // id of an application: the choice follows it when the order changes
    property string armed: "" // id waiting for the second Enter
    property real armedAt: 0

    readonly property var apps: info?.apps[sort] ?? []
    readonly property var current: apps.find(a => a.id === selected) ?? null
    onAppsChanged: {
        if (!current) {
            selected = apps[0]?.id ?? "";
            armed = "";
        }
    }

    function open() {
        win.toFocusedScreen();
        sort = "cpu";
        armed = "";
        selected = apps[0]?.id ?? "";
        shown = true;
        box.forceActiveFocus();
    }
    function close() { shown = false; }
    function select(id) {
        if (selected !== id)
            armed = "";
        selected = id;
    }
    function move(delta) {
        const i = apps.findIndex(a => a.id === selected);
        const app = apps[Math.max(0, Math.min(apps.length - 1, i + delta))];
        if (app)
            select(app.id);
    }
    function press() { // first time: asks; second time: stops
        if (!current?.canStop)
            return;
        if (armed !== current.id) {
            armed = current.id;
            armedAt = Date.now();
            disarm.restart();
        } else if (Date.now() - armedAt > 400) { // a double click is not a confirmation
            Quickshell.execDetached([Quickshell.shellPath("system/system.py"), "stop", current.id]);
            armed = "";
        }
    }
    Timer { id: disarm; interval: 4000; onTriggered: root.armed = "" }

    function level(value, warnFrom, badFrom) {
        return value >= badFrom ? bad : value >= warnFrom ? warn : good;
    }
    function gb(bytes) { return (bytes / 1073741824).toFixed(1); }
    function percent(part) { return part && part.total ? Math.round(100 * part.used / part.total) : 0; }
    function duration(seconds) {
        const d = Math.floor(seconds / 86400), h = Math.floor(seconds / 3600) % 24, m = Math.floor(seconds / 60) % 60;
        return (d ? d + " d " : "") + (d || h ? h + " h " : "") + (d ? "" : m + " min");
    }

    Process {
        command: [Quickshell.shellPath("system/system.py")]
        running: root.shown
        stdout: SplitParser {
            onRead: line => {
                try { root.info = JSON.parse(line); } catch (e) {}
            }
        }
    }

    // Speed test: goes on when the panel is closed, the last result stays until the next one
    property string phase: "" // "" | down | up
    property var speeds: ({ down: 0, up: 0 }) // Mbps
    property var lastSpeeds: speeds // shown again after a cancelled or failed test
    property var testedAt: null
    property string testError: ""
    readonly property int speedScale: speedScales.find(x => x >= Math.max(speeds.down, speeds.up)) ?? 10000
    readonly property bool offline: info !== null && !info.net.online

    function toggleTest() { // starts, or cancels
        if (phase) {
            endTest("");
        } else if (!offline && !tester.running) {
            lastSpeeds = speeds;
            speeds = { down: 0, up: 0 };
            testError = "";
            phase = "down";
            tester.running = true;
        }
    }
    function endTest(error) {
        phase = "";
        speeds = lastSpeeds;
        testError = error;
        tester.running = false;
    }
    function testDate() {
        const today = testedAt.toDateString() === new Date().toDateString();
        return Qt.formatDateTime(testedAt, today ? "HH:mm" : "d MMM HH:mm");
    }
    Process {
        id: tester
        command: [Quickshell.shellPath("system/speedtest.py")]
        stdout: SplitParser {
            onRead: line => {
                if (!root.phase) // cancelled
                    return;
                let r;
                try { r = JSON.parse(line); } catch (e) { return; }
                if (r.error) {
                    root.endTest(r.error === "HTTP 429" ? "Too many tests, try later" : "Test failed");
                    return;
                }
                root.speeds = { down: r.down, up: r.up };
                if (r.phase === "done") {
                    root.testedAt = new Date();
                    root.phase = "";
                } else {
                    root.phase = r.phase;
                }
            }
        }
        onExited: if (root.phase) root.endTest("Test failed")
    }

    IpcHandler {
        target: "system"
        function toggle(): void { root.shown ? root.close() : root.open(); }
        function close(): void { root.close(); }
    }

    component Small: Label {
        font.pixelSize: 13
        opacity: 0.8
    }
    component Heading: Label {
        color: Style.primary
        font.pixelSize: 13
        font.weight: Font.DemiBold
        font.letterSpacing: 1.5
    }

    component Gauge: Item { // from 20 to 100 degrees
        id: gauge
        property string name
        property var part // cpu or gpu
        readonly property bool known: (part?.temp ?? null) !== null
        readonly property color ink: known ? root.level(part.temp, root.warnAt, root.badAt) : Style.on_surface
        property real fill: known ? Math.max(0, Math.min(1, (part.temp - 20) / 80)) : 0
        Behavior on fill { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        height: 160

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Qt.alpha(Style.on_surface, 0.15)
                strokeWidth: 10
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                PathAngleArc {
                    centerX: gauge.width / 2; centerY: 78
                    radiusX: 60; radiusY: 60
                    startAngle: 135; sweepAngle: 270
                }
            }
            ShapePath {
                strokeColor: gauge.ink
                strokeWidth: 10
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                PathAngleArc {
                    centerX: gauge.width / 2; centerY: 78
                    radiusX: 60; radiusY: 60
                    startAngle: 135; sweepAngle: 270 * gauge.fill
                }
            }
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 54
            text: gauge.known ? gauge.part.temp + "°" : "–"
            color: gauge.ink
            font.pixelSize: 36
            font.weight: Font.DemiBold
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 112
            text: gauge.name
            font.weight: Font.DemiBold
        }
        Small {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 142
            text: (gauge.part?.fan ?? null) !== null ? "Fan " + gauge.part.fan + " rpm" : ""
        }
    }

    component SpeedGauge: Item { // from 0 to speedScale
        id: sg
        property string name
        property real mbps
        property bool active
        property real fill: Math.min(1, mbps / root.speedScale)
        Behavior on fill { NumberAnimation { duration: 200 } }
        height: 142
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Qt.alpha(Style.on_surface, 0.15); strokeWidth: 10
                fillColor: "transparent"; capStyle: ShapePath.FlatCap
                PathAngleArc { centerX: sg.width / 2; centerY: 70; radiusX: 60; radiusY: 60; startAngle: 135; sweepAngle: 270 }
            }
            ShapePath {
                strokeColor: Style.primary; strokeWidth: 10
                fillColor: "transparent"; capStyle: ShapePath.FlatCap
                PathAngleArc { centerX: sg.width / 2; centerY: 70; radiusX: 60; radiusY: 60; startAngle: 135; sweepAngle: 270 * sg.fill }
            }
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 42
            text: sg.mbps <= 0 ? "–" : sg.mbps < 10 ? sg.mbps.toFixed(1) : Math.round(sg.mbps)
            font.pixelSize: 34; font.weight: Font.DemiBold
        }
        Small { anchors.horizontalCenter: parent.horizontalCenter; y: 82; text: "Mbps" }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 112
            text: sg.name; font.weight: Font.DemiBold
            color: sg.active ? Style.primary : Style.on_surface
        }
    }

    component Bar: Column {
        id: bar
        property string name
        property string detail
        property real value
        property string status: "" // shown instead of the percentage
        spacing: 6
        Item {
            width: parent.width
            height: 20
            Label { text: bar.name; font.weight: Font.DemiBold }
            Small { x: 80; y: 1; text: bar.detail }
            Label {
                anchors.right: parent.right
                text: bar.status || bar.value + "%"
                color: bar.status ? Style.on_surface : root.level(bar.value, root.warnAt, root.badAt)
                opacity: bar.status ? 0.6 : 1
                font.weight: Font.DemiBold
            }
        }
        Rectangle {
            width: parent.width
            height: 8
            color: Qt.alpha(Style.on_surface, 0.15)
            Rectangle {
                width: bar.status ? 0 : parent.width * Math.min(1, bar.value / 100)
                height: parent.height
                color: root.level(bar.value, root.warnAt, root.badAt)
                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
            }
        }
    }

    SlidePanel {
        id: win
        layerName: "system-panel"
        shown: root.shown
        onDismissed: root.close()
        fromRight: true
        implicitWidth: root.panelWidth + Style.gap
        implicitHeight: win.boxHeight + win.topGap
        boxHeight: content.implicitHeight + 32

        Item {
            id: box
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                switch (event.key) {
                case Qt.Key_Up: root.move(-1); break;
                case Qt.Key_Down: root.move(1); break;
                case Qt.Key_Tab: root.sort = root.sort === "cpu" ? "mem" : "cpu"; break;
                case Qt.Key_Return:
                case Qt.Key_Enter: if (!event.isAutoRepeat) root.press(); break;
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
                    height: 26
                    Heading { text: "SYSTEM" }
                    Small {
                        anchors.right: parent.right
                        text: !root.info ? "" : "Up " + root.duration(root.info.uptime)
                            + (root.info.watts === null ? "" : "  ·  " + root.info.watts + " W")
                    }
                }

                Rectangle { // temperatures
                    width: parent.width
                    height: 184
                    color: Style.field
                    Row {
                        x: 12; y: 12
                        Gauge { width: (content.width - 24) / 2; name: "CPU"; part: root.info?.cpu }
                        Gauge { width: (content.width - 24) / 2; name: "GPU"; part: root.info?.gpu }
                    }
                }

                Rectangle { // internet speed test
                    id: network
                    readonly property var net: root.info?.net ?? null
                    readonly property var ms: net?.ping ?? null
                    width: parent.width
                    height: 236
                    color: Style.field
                    Label { x: 12; y: 10; text: "Speed test"; font.weight: Font.DemiBold }
                    Label {
                        anchors.right: parent.right; anchors.rightMargin: 12
                        y: 10
                        text: network.ms !== null ? "Ping " + Math.round(network.ms) + " ms" : root.offline ? "Offline" : ""
                        color: network.ms !== null ? root.level(network.ms, root.slowPing, root.badPing) : root.bad
                        font.weight: Font.DemiBold
                    }
                    Row {
                        x: 12; y: 40
                        SpeedGauge { width: (content.width - 24) / 2; name: "Download"; mbps: root.speeds.down; active: root.phase === "down" }
                        SpeedGauge { width: (content.width - 24) / 2; name: "Upload"; mbps: root.speeds.up; active: root.phase === "up" }
                    }
                    Small {
                        x: 12; y: 201
                        text: root.phase === "down" ? "Testing download…" : root.phase === "up" ? "Testing upload…"
                            : root.testError ? root.testError
                            : root.testedAt ? "Last test " + (root.shown, root.testDate()) : "Not tested yet"
                    }
                    Rectangle {
                        id: testButton
                        readonly property bool strong: !root.phase && !root.offline
                        anchors.right: parent.right; anchors.rightMargin: 12
                        y: 192
                        width: 110; height: 32
                        color: strong ? Style.primary : Qt.alpha(Style.on_surface, 0.15)
                        Label {
                            anchors.centerIn: parent
                            text: root.phase ? "Cancel" : "Launch"
                            color: testButton.strong ? Style.on_primary : Style.on_surface
                            opacity: root.offline && !root.phase ? 0.5 : 1
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: root.phase !== "" || !root.offline
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleTest()
                        }
                    }
                }

                Rectangle { // load
                    width: parent.width
                    height: bars.implicitHeight + 24
                    color: Style.field
                    Column {
                        id: bars
                        x: 12; y: 12
                        width: parent.width - 24
                        spacing: 14
                        Bar {
                            width: parent.width
                            name: "CPU"
                            detail: root.info?.cpu.name ?? ""
                            value: root.info?.cpu.load ?? 0
                        }
                        Bar {
                            readonly property var gpu: root.info?.gpu ?? null
                            width: parent.width
                            name: "GPU"
                            detail: gpu?.name ?? ""
                            value: gpu?.load ?? 0
                            status: gpu?.asleep ? "Asleep" : (gpu?.load ?? null) === null ? "–" : ""
                        }
                        Bar {
                            width: parent.width
                            name: "Memory"
                            detail: root.info ? root.gb(root.info.mem.used) + " / " + root.gb(root.info.mem.total) + " GB" : ""
                            value: root.percent(root.info?.mem)
                        }
                        Bar {
                            width: parent.width
                            name: "Disk"
                            detail: !root.info ? "" : Math.round(root.info.disk.used / 1e9) + " / " + Math.round(root.info.disk.total / 1e9) + " GB"
                                + (root.info.disk.temp === null ? "" : "  ·  " + root.info.disk.temp + "°")
                            value: root.percent(root.info?.disk)
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 32
                    Heading { y: 10; text: "TOP PROCESSES" }
                    Repeater { // a click sorts by this column
                        model: [{ id: "cpu", text: "CPU" }, { id: "mem", text: "Memory" }]
                        Small {
                            id: column
                            required property var modelData
                            readonly property bool active: root.sort === modelData.id
                            x: modelData.id === "cpu" ? 290 - width : parent.width - 12 - width
                            y: 10
                            text: modelData.text
                            color: active ? Style.primary : Style.on_surface
                            opacity: active ? 1 : 0.6
                            font.weight: active ? Font.DemiBold : Font.Normal
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.sort = column.modelData.id
                            }
                        }
                    }
                }

                Column {
                    width: parent.width
                    Repeater {
                        model: root.rows // the rows stay the same objects when the numbers change
                        Rectangle {
                            id: row
                            required property int index
                            readonly property var app: root.apps[index] ?? null
                            readonly property bool chosen: app !== null && app.id === root.selected
                            readonly property bool asking: chosen && root.armed === app.id
                            width: content.width
                            height: 32
                            color: asking ? Qt.alpha(root.bad, 0.35) : chosen ? Style.selection : "transparent"
                            Label {
                                x: 12
                                width: (row.asking ? row.width - 24 : 225)
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: !row.app ? "" : row.asking ? "Stop " + row.app.name + "? Enter again" : row.app.name
                            }
                            Label {
                                visible: !row.asking
                                x: 290 - width
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.app ? row.app.cpu.toFixed(1) + "%" : ""
                            }
                            Label {
                                visible: !row.asking
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: !row.app ? "" : row.app.mem < 1e8 ? Math.round(row.app.mem / 1048576) + " MB" : root.gb(row.app.mem) + " GB"
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: row.app !== null
                                hoverEnabled: true
                                cursorShape: row.app?.canStop ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onPositionChanged: root.select(row.app.id)
                                onClicked: { root.select(row.app.id); root.press(); }
                            }
                        }
                    }
                }
            }
        }
    }
}
