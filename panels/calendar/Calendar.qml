// Calendar (SUPER + CTRL + C). Slides down at the top center of the active screen.
//   quickshell -p ~/.config/panels ipc call calendar toggle
//
// The dates come from Qt's own MonthGrid, DayOfWeekRow and WeekNumberColumn.
// It shows dates only, not events: those are in GNOME Calendar (bottom button).
//
// Keys: arrows = move through the days (the month follows), PageUp/PageDown = month,
//       digits = type a year (or click on it), Space or Home = today,
//       Enter = open GNOME Calendar on the selected day, Esc = close.
// The mouse wheel and the two header buttons change the month.

import QtQuick
import QtQuick.Controls.Basic
import Quickshell
import Quickshell.Io
import "../shared"

Scope {
    id: root

    // @config Panels: Calendar
    // Settings
    readonly property int panelWidth: 420
    readonly property int rowHeight: 40
    readonly property int weekWidth: 36
    readonly property var language: Qt.locale("en_GB") // English names, week starting on Monday (en_US: Sunday)

    property bool shown: false
    property date today: new Date()
    property date selected: new Date()
    readonly property int month: selected.getMonth() // 0 to 11
    readonly property int year: selected.getFullYear()
    readonly property bool onToday: selected.toDateString() === today.toDateString()

    function goToday() {
        today = new Date();
        selected = today;
    }
    function moveDays(days) { selected = new Date(year, month, selected.getDate() + days); }
    // Same day in another month; the 31st becomes the last day of a shorter month
    function show(y, m) {
        const last = new Date(y, m + 1, 0).getDate();
        selected = new Date(y, m, Math.min(selected.getDate(), last));
    }
    function move(months) { show(year, month + months); }
    function open() {
        win.toFocusedScreen();
        goToday();
        shown = true;
        box.forceActiveFocus();
    }
    function close() { shown = false; }
    function openEvents() {
        Quickshell.execDetached(["gnome-calendar", "--date", Qt.formatDate(selected, "yyyy-MM-dd")]);
        close();
    }
    function capitalized(s) { return s.charAt(0).toUpperCase() + s.slice(1); }

    Timer { // midnight while the panel is open
        interval: 30000
        repeat: true
        running: root.shown
        onTriggered: if (new Date().toDateString() !== root.today.toDateString()) root.today = new Date()
    }

    IpcHandler {
        target: "calendar"
        function toggle(): void { root.shown ? root.close() : root.open(); }
        function close(): void { root.close(); }
    }

    component Chip: Rectangle {
        id: chip
        property alias text: chipLabel.text
        property alias fontSize: chipLabel.font.pixelSize
        signal pressed
        color: mouse.containsMouse ? Style.selection : Style.field
        Label {
            id: chipLabel
            anchors.centerIn: parent
            font.weight: Font.DemiBold
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.pressed()
        }
    }

    SlidePanel {
        id: win
        layerName: "calendar-panel"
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
                if (/^[1-9]$/.test(event.text)) {
                    yearField.edit(event.text);
                    event.accepted = true;
                    return;
                }
                switch (event.key) {
                case Qt.Key_Left: root.moveDays(-1); break;
                case Qt.Key_Right: root.moveDays(1); break;
                case Qt.Key_Up: root.moveDays(-7); break;
                case Qt.Key_Down: root.moveDays(7); break;
                case Qt.Key_PageUp: root.move(-1); break;
                case Qt.Key_PageDown: root.move(1); break;
                case Qt.Key_Space:
                case Qt.Key_Home: root.goToday(); break;
                case Qt.Key_Return:
                case Qt.Key_Enter: if (!event.isAutoRepeat) root.openEvents(); break;
                case Qt.Key_Escape: root.close(); break;
                default: return;
                }
                event.accepted = true;
            }

            WheelHandler {
                property real turned: 0 // touchpads send many small steps
                onWheel: event => {
                    turned += event.angleDelta.y;
                    if (Math.abs(turned) < 120)
                        return;
                    root.move(turned > 0 ? -1 : 1);
                    turned = 0;
                }
            }

            Column {
                id: content
                x: 20; y: 20
                width: parent.width - 40
                spacing: 16

                Item { // previous month, title, next month
                    width: parent.width
                    height: 36
                    Chip {
                        width: 36; height: 36
                        text: "‹"
                        fontSize: 22
                        onPressed: root.move(-1)
                    }
                    Row {
                        anchors.centerIn: parent
                        spacing: 2
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.capitalized(root.language.standaloneMonthName(root.month))
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                        }
                        Rectangle { // year: click or type digits to change it
                            anchors.verticalCenter: parent.verticalCenter
                            width: 62; height: 32
                            color: yearField.activeFocus || yearMouse.containsMouse ? Style.selection : "transparent"
                            TextInput {
                                id: yearField
                                function edit(start) {
                                    text = start || String(root.year);
                                    forceActiveFocus();
                                    if (!start)
                                        selectAll();
                                }
                                function showYear() { text = Qt.binding(() => String(root.year)); }
                                anchors.fill: parent
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                color: Style.on_surface
                                selectionColor: Style.primary
                                selectedTextColor: Style.on_primary
                                font.family: Style.fontFamily
                                font.pixelSize: 20
                                font.weight: Font.DemiBold
                                maximumLength: 4
                                validator: RegularExpressionValidator { regularExpression: /[1-9][0-9]{0,3}/ }
                                onTextEdited: if (text.length === 4) { // complete: applied at once
                                    root.show(Number(text), root.month);
                                    box.forceActiveFocus();
                                }
                                // Left unfinished: back to the year shown
                                onActiveFocusChanged: if (!activeFocus) showYear()
                                Component.onCompleted: showYear()
                                Keys.onPressed: event => {
                                    switch (event.key) {
                                    case Qt.Key_Return:
                                    case Qt.Key_Enter:
                                    case Qt.Key_Escape: box.forceActiveFocus(); break;
                                    default: return;
                                    }
                                    event.accepted = true;
                                }
                            }
                            MouseArea {
                                id: yearMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.IBeamCursor
                                onClicked: yearField.edit("")
                            }
                        }
                    }
                    Chip {
                        anchors.right: parent.right
                        width: 36; height: 36
                        text: "›"
                        fontSize: 22
                        onPressed: root.move(1)
                    }
                }

                Item {
                    width: parent.width
                    height: days.height + grid.height

                    DayOfWeekRow {
                        id: days
                        x: root.weekWidth
                        width: parent.width - x
                        height: 28
                        padding: 0
                        spacing: 0
                        locale: root.language
                        delegate: Label {
                            required property string shortName
                            text: shortName.replace(".", "")
                            font.pixelSize: 13
                            opacity: 0.7
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    WeekNumberColumn {
                        anchors.top: days.bottom
                        width: root.weekWidth
                        height: grid.height
                        padding: 0
                        spacing: 0
                        month: root.month
                        year: root.year
                        locale: root.language
                        delegate: Label {
                            required property int weekNumber
                            text: weekNumber
                            color: Style.primary
                            font.pixelSize: 12
                            opacity: 0.6
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    MonthGrid {
                        id: grid
                        anchors.top: days.bottom
                        x: root.weekWidth
                        width: parent.width - x
                        height: root.rowHeight * 6
                        padding: 0
                        spacing: 0
                        month: root.month
                        year: root.year
                        locale: root.language
                        delegate: Item {
                            id: cell
                            required property var model
                            readonly property bool isToday: model.day === root.today.getDate()
                                && model.month === root.today.getMonth() && model.year === root.today.getFullYear()
                            readonly property bool isSelected: model.day === root.selected.getDate()
                                && model.month === root.month && model.year === root.year
                            Rectangle { // today = full, selected day = outlined
                                anchors.centerIn: parent
                                width: 34; height: 34
                                visible: cell.isToday || cell.isSelected
                                color: cell.isToday ? Style.primary : Style.selection
                                border.color: cell.isToday ? Style.on_surface : Style.primary
                                border.width: cell.isSelected ? 2 : 0
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.selected = new Date(cell.model.year, cell.model.month, cell.model.day);
                                    box.forceActiveFocus();
                                }
                            }
                            Label {
                                anchors.centerIn: parent
                                text: cell.model.day
                                color: cell.isToday ? Style.on_primary : Style.on_surface
                                font.weight: cell.isToday ? Font.DemiBold : Font.Normal
                                opacity: cell.isToday || cell.model.month === root.month ? 1 : 0.35
                            }
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8
                    Chip {
                        width: (parent.width - 8) / 2
                        height: 44
                        text: "Today"
                        opacity: root.onToday ? 0.5 : 1
                        onPressed: root.goToday()
                    }
                    Chip {
                        width: (parent.width - 8) / 2
                        height: 44
                        text: "Open events"
                        onPressed: root.openEvents()
                    }
                }
            }
        }
    }
}
