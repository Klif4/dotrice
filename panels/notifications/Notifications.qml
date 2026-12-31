// Notifications, in place of SwayNC: popups at the top right, and the list of
// past ones (SUPER + N, or the tile of the control center). Commands:
//   quickshell -p ~/.config/panels ipc call notifications toggle
//   quickshell -p ~/.config/panels ipc call notifications dnd
//
// Popup: click = open, cross or right click = remove, mouse over it = stays
// List:  Up/Down = move, Enter = open, Delete = remove, Esc = close
//        Up from the first one = buttons, then Left/Right
//        From the control center: Esc / Backspace = back to it
//
// The list is kept in memory only: it is empty again after a restart.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import "../shared"

Scope {
    id: root

    // @config Panels: Notifications
    // Settings
    readonly property int panelWidth: 440
    readonly property int popupWidth: 380
    readonly property int maxPopups: 4
    readonly property int maxKept: 50
    readonly property int maxListHeight: 620
    // Seconds on screen, when the app does not ask for a duration
    readonly property var seconds: ({ low: 2, normal: 4, critical: 6 })

    property bool shown: false
    property bool dnd: false // do not disturb: only critical ones pop up
    property int selected: 0 // -1 = buttons
    property int button: 0
    property var popups: []
    property var leaving: [] // popups on their way out, still in the list above
    property var arrived: ({}) // id -> time
    readonly property var notes: [...server.trackedNotifications.values].filter(n => n).reverse()
    property bool fromCenter: false // opened by its tile: has a back button
    signal back
    readonly property var buttons: [
        ...(fromCenter ? [{ id: "back", text: "" }] : []),
        { id: "clear", text: "Clear all" },
        { id: "dnd", text: "Do not disturb: " + (dnd ? "On" : "Off") }
    ]

    onNotesChanged: selected = Math.min(selected, Math.max(0, notes.length - 1))

    function open() { openFrom(false); }
    function openFrom(center) {
        fromCenter = center;
        button = center ? 0 : 1; // back, else do not disturb: never "Clear all" by default
        win.toFocusedScreen();
        selected = 0;
        popups = [];
        leaving = [];
        clock.now = Date.now();
        shown = true;
        list.positionViewAtBeginning();
        box.forceActiveFocus();
    }
    function close() { shown = false; }
    function leave() { // Esc
        close();
        if (fromCenter)
            back();
    }
    function press(id) {
        if (id === "back")
            leave();
        else if (id === "dnd")
            dnd = !dnd;
        else
            for (const n of [...notes])
                n.dismiss();
    }
    function move(delta) {
        selected = Math.max(-1, Math.min(notes.length - 1, selected + delta));
        if (selected >= 0)
            list.positionViewAtIndex(selected, ListView.Contain);
    }
    // Same as a click: what the app planned, then the notification is done
    function activate(n) {
        if (!n)
            return;
        const action = n.actions.find(a => a.identifier === "default");
        if (action)
            run(n, action);
        else
            n.dismiss();
        if (action)
            close();
    }
    function run(n, action) {
        hide(n);
        const stays = n.resident;
        action.invoke(); // also closes it, unless the app wants to keep it
        if (!stays && notes.includes(n))
            n.dismiss();
    }
    function trim() {
        for (const n of notes.slice(maxKept))
            n.dismiss();
    }
    function hide(n) {
        if (popups.includes(n) && !leaving.includes(n))
            leaving = [...leaving, n];
    }
    function gone(n) { // its animation is over
        popups = popups.filter(p => p !== n);
        leaving = leaving.filter(p => p !== n);
    }
    function expire(n) { // leaves the screen, stays in the list
        hide(n);
        if (n.transient)
            n.expire();
    }
    function popUp(n) {
        if (shown)
            return;
        if (dnd && n.urgency !== NotificationUrgency.Critical) {
            if (n.transient) // not meant for the list
                n.expire();
            return;
        }
        if (popups.length === 0)
            popupWin.toFocusedScreen();
        leaving = leaving.filter(p => p !== n);
        popups = [n, ...popups.filter(p => p !== n)];
        popups.filter(p => !leaving.includes(p)).slice(maxPopups).forEach(hide);
    }
    function timeout(n) {
        if (n.expireTimeout > 0)
            return n.expireTimeout; // milliseconds
        return 1000 * (n.urgency === NotificationUrgency.Low ? seconds.low
            : n.urgency === NotificationUrgency.Critical ? seconds.critical : seconds.normal);
    }
    function ago(n, now) {
        const t = arrived[n.id];
        const m = t ? Math.floor((now - t) / 60000) : -1;
        return m < 0 ? "" : m < 1 ? "now" : m < 60 ? m + " min" : m < 1440 ? Math.floor(m / 60) + " h" : Math.floor(m / 1440) + " d";
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        actionsSupported: true
        imageSupported: true
        onNotification: n => {
            n.tracked = true;
            root.arrived[n.id] = Date.now();
            n.closed.connect(() => root.hide(n));
            // Text changed by the app after the popup has left: shown again
            const again = () => {
                root.arrived[n.id] = Date.now();
                if (!root.popups.includes(n) || root.leaving.includes(n))
                    root.popUp(n);
            };
            n.summaryChanged.connect(again);
            n.bodyChanged.connect(again);
            Qt.callLater(root.trim);
            if (!n.lastGeneration)
                root.popUp(n);
        }
    }

    // SwayNC may have started first: it has to leave the place
    Process { command: [Quickshell.shellPath("notifications/notif.sh")]; running: true }

    IpcHandler {
        target: "notifications"
        function toggle(): void { root.shown ? root.close() : root.open(); }
        function close(): void { root.close(); }
        function dnd(): void { root.dnd = !root.dnd; }
        function count(): int { return root.notes.length; } // used by swaync-client
    }

    Timer {
        id: clock
        property real now: Date.now()
        interval: 30000
        repeat: true
        running: root.shown
        onTriggered: now = Date.now()
    }

    // --------------------------------------------------------------- Popups

    PanelWindow {
        id: popupWin
        function toFocusedScreen() { const s = Style.focusedScreen(); if (s) screen = s; }

        visible: false // set below: stays until the last one has left
        onVisibleChanged: if (!visible) Style.panelHidden()
        color: "transparent"
        anchors { top: true; right: true }
        // Next to a panel already open, not over it
        margins.right: Style.gap + (Style.rightWidth ? Style.rightWidth + Style.gap : 0)
        implicitWidth: root.popupWidth
        implicitHeight: 800 // fixed: clicks go through around the popups
        exclusiveZone: 0
        mask: Region { item: popupArea }
        WlrLayershell.namespace: "notification-popups"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Timer { id: unmap; interval: 50; onTriggered: popupWin.visible = root.popups.length > 0 }
        Connections {
            target: root
            function onPopupsChanged() {
                if (root.popups.length > 0)
                    popupWin.visible = true;
                else
                    unmap.restart();
            }
        }

        Item {
            id: popupArea
            width: parent.width
            height: popupList.y + popupList.contentHeight
        }
        ListView {
            id: popupList
            y: Style.gap
            width: parent.width
            height: parent.height - y
            interactive: false
            spacing: Style.gap
            model: ScriptModel { values: root.popups }
            displaced: Transition {
                NumberAnimation { property: "y"; duration: Style.openMs; easing.type: Easing.OutCubic }
                NumberAnimation { property: "opacity"; to: 1; duration: Style.openMs }
            }

            delegate: Rectangle {
                id: popup
                required property var modelData
                readonly property bool critical: !!modelData && modelData.urgency === NotificationUrgency.Critical
                width: popupList.width
                height: popupCard.implicitHeight
                // Slides down from the top edge, pushing the others
                property real slide: 0
                // The top one leaves by the top, like the panels; the others fade
                readonly property bool out: root.leaving.includes(modelData)
                onOutChanged: {
                    if (out) {
                        (y < 1 ? leaveUp : fade).start();
                    } else {
                        leaveUp.stop();
                        fade.stop();
                        opacity = 1;
                        progress = 0;
                    }
                }
                NumberAnimation {
                    id: leaveUp
                    target: popup; property: "slide"; to: 0
                    duration: Style.closeMs; easing.type: Easing.InCubic
                    onFinished: root.gone(popup.modelData)
                }
                NumberAnimation {
                    id: fade
                    target: popup; property: "opacity"; to: 0
                    duration: Style.closeMs
                    onFinished: root.gone(popup.modelData)
                }
                // Keeps its text until then, even when the app has closed it
                RetainableLock { object: popup.modelData; locked: true }

                // Counted in frames really drawn: the window takes a moment to appear, an
                // ordinary animation would be over before its first image
                property real progress: 0
                FrameAnimation {
                    running: popup.progress < 1 && !popup.out && popupWin.backingWindowVisible
                    onTriggered: {
                        if (currentFrame < 2)
                            return;
                        popup.progress = Math.min(1, popup.progress + Math.min(frameTime, 0.02) * 1000 / Style.openMs);
                        popup.slide = 1 - Math.pow(1 - popup.progress, 3); // same curve as the panels
                    }
                }
                transform: Translate { y: -(popup.height + Style.gap) * (1 - popup.slide) }
                color: Style.followWallpaper ? Style.surface : "transparent"
                clip: true

                Backdrop { anchors.fill: parent }
                HoverHandler { id: hover }
                Timer {
                    id: life
                    interval: popup.modelData ? root.timeout(popup.modelData) : 1000
                    running: !hover.hovered && !popup.out
                    onTriggered: if (popup.modelData) root.expire(popup.modelData)
                }
                Connections { // the app changed its text: shown again for the full time
                    target: popup.modelData
                    function onBodyChanged() { life.restart(); }
                    function onSummaryChanged() { life.restart(); }
                }
                enabled: !out
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: event => event.button === Qt.RightButton ? popup.modelData.dismiss() : root.activate(popup.modelData)
                }
                NotificationCard {
                    id: popupCard
                    width: parent.width
                    note: popup.modelData
                    onCloseClicked: popup.modelData.dismiss()
                    onActionClicked: action => root.run(popup.modelData, action)
                }
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.color: popup.critical ? Style.error : Style.outline
                    border.width: Style.outlineWidth
                }
            }
        }
    }

    // ----------------------------------------------------------------- List

    SlidePanel {
        id: win
        layerName: "notifications-panel"
        shown: root.shown
        onDismissed: root.close()
        animateHeight: true
        implicitWidth: root.panelWidth
        implicitHeight: root.maxListHeight + 160 // fixed: only the box changes size
        boxHeight: content.implicitHeight + 32

        Item {
            id: box
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                const top = root.selected === -1;
                switch (event.key) {
                case Qt.Key_Up: root.move(-1); break;
                case Qt.Key_Down: root.move(1); break;
                case Qt.Key_Left: if (top) root.button = Math.max(0, root.button - 1); break;
                case Qt.Key_Right: if (top) root.button = Math.min(root.buttons.length - 1, root.button + 1); break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    if (event.isAutoRepeat) break;
                    if (top) root.press(root.buttons[root.button].id);
                    else root.activate(root.notes[root.selected]);
                    break;
                case Qt.Key_Delete:
                    if (!top && root.notes[root.selected]) root.notes[root.selected].dismiss();
                    break;
                case Qt.Key_Backspace: if (root.fromCenter) root.leave(); break;
                case Qt.Key_Escape: root.leave(); break;
                default: return;
                }
                event.accepted = true;
            }

            Column {
                id: content
                x: 16; y: 16
                width: parent.width - 32
                spacing: 10

                Item {
                    width: parent.width
                    height: 34
                    Rectangle { // back button, same as in the control center
                        visible: root.fromCenter
                        width: title.x + title.width + 12
                        height: parent.height
                        color: root.selected === -1 && root.button === 0 ? Style.selection : "transparent"
                        Text {
                            x: 4
                            anchors.verticalCenter: parent.verticalCenter
                            text: String.fromCodePoint(0xF0141)
                            color: Style.primary
                            font.family: Style.iconFamily
                            font.pixelSize: 20
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: { root.selected = -1; root.button = 0; }
                            onClicked: root.press("back")
                        }
                    }
                    Label {
                        id: title
                        x: root.fromCenter ? 30 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: "NOTIFICATIONS"
                        color: Style.primary
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.5
                    }
                    Row {
                        anchors.right: parent.right
                        spacing: 6
                        Repeater {
                            model: root.buttons.length
                            Rectangle {
                                id: chip
                                required property int index
                                visible: root.buttons[index]?.id !== "back"
                                width: chipText.implicitWidth + 24
                                height: 34
                                color: root.selected === -1 && root.button === index ? Style.selection : Style.field
                                Label {
                                    id: chipText
                                    anchors.centerIn: parent
                                    text: root.buttons[chip.index]?.text ?? ""
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPositionChanged: { root.selected = -1; root.button = chip.index; }
                                    onClicked: root.press(root.buttons[chip.index].id)
                                }
                            }
                        }
                    }
                }

                ListView {
                    id: list
                    width: parent.width
                    height: Math.min(contentHeight, root.maxListHeight)
                    visible: count > 0
                    clip: true
                    spacing: 6
                    boundsBehavior: Flickable.StopAtBounds
                    cacheBuffer: 2000
                    model: ScriptModel { values: root.notes }

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        width: list.width
                        height: rowCard.implicitHeight
                        color: root.selected === index ? Style.selection : Style.field
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: root.selected = row.index
                            onClicked: root.activate(row.modelData)
                        }
                        NotificationCard {
                            id: rowCard
                            width: parent.width
                            note: row.modelData
                            when: row.modelData ? root.ago(row.modelData, clock.now) : ""
                            onCloseClicked: row.modelData.dismiss()
                            onActionClicked: action => { root.run(row.modelData, action); root.close(); }
                        }
                    }
                }
                Label {
                    visible: root.notes.length === 0
                    leftPadding: 10
                    opacity: 0.7
                    text: "No notification"
                }
            }
        }
    }
}
