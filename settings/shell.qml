//@ pragma AppId hypr-custom-settings

// Settings app: a normal window, opened from the launcher (open.sh).
//   defaults.json     default values
//   ../settings.json  what was changed here
//   Store.qml         reads and writes them, tells Hyprland
//   shared            link to ../panels/shared: colors and fonts only, the look
//                     is the one of an application, not of a panel
// To add a setting: defaults.json, a SliderRow or SwitchRow below, and the file
// that uses it: Lua (hyprland/settings.lua) or panel (panels/shared/Settings.qml).

import QtQuick
import Quickshell
import "shared"

FloatingWindow {
    id: win
    title: "Settings"
    implicitWidth: 900
    implicitHeight: 680
    minimumSize: Qt.size(420, 300)
    color: background
    onClosed: {
        Store.flush();
        Qt.quit();
    }

    // Plain colors, made from the theme
    function shade(amount) { return Qt.tint(Style.surface, Qt.alpha(Style.on_surface, amount)); }
    readonly property color background: shade(0.02)
    readonly property color sidebarColor: shade(0.06)
    readonly property color card: shade(0.08)
    readonly property color line: shade(0.15)
    readonly property color track: shade(0.25)

    readonly property var pages: [
        { title: "Appearance", icon: "\uf1fc" }, // paint brush
        { title: "Panels", icon: "\uf2d0" } // window
    ]
    property int pageIndex: 0

    component Click: MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
    }

    component TextButton: Rectangle {
        id: button
        property alias text: buttonLabel.text
        signal clicked
        width: buttonLabel.width + 28; height: 36
        radius: 8
        color: buttonMouse.containsMouse ? win.track : win.line
        Label { id: buttonLabel; anchors.centerIn: parent }
        Click { id: buttonMouse; onClicked: button.clicked() }
    }

    // Title, "Reset all" for its own settings, then its groups
    component Page: Column {
        id: page
        required property int index
        readonly property var keys: keysIn(page)
        function keysIn(item) {
            return item.key !== undefined ? [item.key] : [].concat(...Array.from(item.children, keysIn));
        }
        visible: win.pageIndex === index
        width: parent.width
        spacing: 26

        Item {
            width: parent.width
            height: 36
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: win.pages[page.index].title
                font.pixelSize: 26
                font.weight: Font.DemiBold
            }
            TextButton {
                anchors.right: parent.right
                visible: page.keys.some(Store.isChanged)
                text: "Reset all"
                onClicked: page.keys.forEach(Store.reset)
            }
        }
        Label {
            width: parent.width
            visible: text !== ""
            text: Store.problem
            color: Style.error
            wrapMode: Text.Wrap
        }
    }

    // Title, then its rows in one rounded card
    component Group: Column {
        id: group
        required property string title
        property string preview: "" // panel opened by the "Show" button
        default property alias rows: list.data
        width: parent.width
        spacing: 10
        Item {
            width: parent.width
            height: groupTitle.height
            Label { id: groupTitle; text: group.title; font.weight: Font.DemiBold }
            Label {
                anchors.right: parent.right
                visible: group.preview !== ""
                text: "Show"
                color: Style.primary
                opacity: showMouse.containsMouse ? 1 : 0.7
                Click {
                    id: showMouse
                    onClicked: Quickshell.execDetached(["quickshell", "-p", Quickshell.env("HOME") + "/.config/panels",
                        "ipc", "call", group.preview, "toggle"])
                }
            }
        }
        Rectangle {
            width: parent.width
            height: list.height
            radius: 12
            color: win.card
            Column { id: list; width: parent.width }
        }
    }

    // Name on the left, control on the right, then the button for the default value
    component SettingRow: Item {
        id: row
        required property string key
        required property string title
        default property alias control: holder.data
        readonly property var value: Store.value(key)

        width: parent.width
        height: 56
        activeFocusOnTab: true

        Rectangle { // between two rows
            visible: row.y > 0
            x: 16
            width: parent.width - 32; height: 1
            color: win.line
        }
        Rectangle { // keyboard focus
            anchors.fill: parent
            anchors.margins: 3
            visible: row.activeFocus
            radius: 10
            color: "transparent"
            border.color: Style.primary
            border.width: 2
        }
        Label {
            id: name
            x: 16
            width: Math.min(200, row.width * 0.35)
            anchors.verticalCenter: parent.verticalCenter
            text: row.title
            elide: Text.ElideRight
            opacity: row.enabled ? 1 : 0.4
        }
        Item {
            id: holder
            anchors.left: name.right
            anchors.leftMargin: 12
            anchors.right: back.left
            anchors.rightMargin: 8
            height: parent.height
            opacity: row.enabled ? 1 : 0.4
        }
        Rectangle {
            id: back
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 32; height: 32
            radius: 16
            visible: Store.isChanged(row.key)
            color: backMouse.containsMouse ? win.line : "transparent"
            Label {
                anchors.centerIn: parent
                text: "\uf0e2" // back arrow
                font.family: Style.iconFamily
                font.pixelSize: 14
                opacity: 0.8
            }
            Click { id: backMouse; onClicked: Store.reset(row.key) }
        }
    }

    component SliderRow: SettingRow {
        id: slider
        property real from: 0
        required property real to
        property real step: 1
        property bool percent: false
        property string unit: " px"
        readonly property real ratio: Math.max(0, Math.min(1, (value - from) / (to - from)))

        function choose(v) {
            const steps = Math.round((Math.max(from, Math.min(to, v)) - from) / step);
            Store.set(key, Number((from + steps * step).toFixed(2)));
        }
        Keys.onLeftPressed: choose(value - step)
        Keys.onRightPressed: choose(value + step)

        Item {
            id: bar
            anchors.left: parent.left
            anchors.right: number.left
            height: parent.height
            readonly property real knobX: (width - knob.width) * slider.ratio
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 6
                radius: 3
                color: win.track
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: bar.knobX + knob.width / 2; height: 6
                radius: 3
                color: Style.primary
            }
            Rectangle {
                id: knob
                anchors.verticalCenter: parent.verticalCenter
                x: bar.knobX
                width: 20; height: 20
                radius: 10
                color: Style.primary
                scale: drag.pressed ? 1.15 : 1
                Behavior on scale { NumberAnimation { duration: 100 } }
            }
            Click {
                id: drag
                preventStealing: true // the page does not scroll while dragging
                function pick(x) {
                    const ratio = (x - knob.width / 2) / (width - knob.width);
                    slider.choose(slider.from + ratio * (slider.to - slider.from));
                }
                onPressed: mouse => pick(mouse.x)
                onPositionChanged: mouse => { if (pressed) pick(mouse.x); }
            }
        }
        Label {
            id: number
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 60
            horizontalAlignment: Text.AlignRight
            text: slider.percent ? Math.round(slider.value * 100) + " %" : slider.value + slider.unit
            opacity: 0.7
        }
    }

    component SwitchRow: SettingRow {
        id: toggle
        function flip() { Store.set(key, !value); }
        Keys.onSpacePressed: flip()
        Keys.onReturnPressed: flip()

        Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 46; height: 26
            radius: 13
            color: toggle.value ? Style.primary : win.track
            Behavior on color { ColorAnimation { duration: 120 } }
            Rectangle {
                x: toggle.value ? parent.width - width - 3 : 3
                anchors.verticalCenter: parent.verticalCenter
                width: 20; height: 20
                radius: 10
                color: toggle.value ? Style.on_primary : Style.on_surface
                Behavior on x { NumberAnimation { duration: 120 } }
            }
        }
        Click { onClicked: toggle.flip() }
    }

    // Left: the pages
    Rectangle {
        id: sidebar
        visible: win.width >= 640
        width: visible ? 220 : 0
        height: parent.height
        color: win.sidebarColor

        Label {
            x: 24; y: 24
            text: "Settings"
            font.pixelSize: 18
            font.weight: Font.DemiBold
        }
        Column {
            x: 12; y: 68
            width: parent.width - 24
            spacing: 4
            Repeater {
                model: win.pages
                Rectangle {
                    id: tab
                    required property var modelData
                    required property int index
                    width: parent.width; height: 40
                    radius: 8
                    color: win.pageIndex === index ? Qt.alpha(Style.primary, 0.2)
                        : tabMouse.containsMouse ? win.line : "transparent"
                    Label {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: tab.modelData.icon
                        font.family: Style.iconFamily
                    }
                    Label {
                        x: 42
                        anchors.verticalCenter: parent.verticalCenter
                        text: tab.modelData.title
                    }
                    Click { id: tabMouse; onClicked: win.pageIndex = tab.index }
                }
            }
        }
    }

    // Right: the page
    Flickable {
        id: view
        anchors.left: sidebar.right
        anchors.right: parent.right
        height: parent.height
        contentHeight: content.height + 56
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Connections {
            target: win
            function onPageIndexChanged() { view.contentY = 0; }
        }

        Column {
            id: content
            y: 24
            width: Math.min(parent.width - 48, 680)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 26

            Row { // narrow window: the pages are here instead of on the left
                visible: !sidebar.visible
                spacing: 8
                Repeater {
                    model: win.pages
                    TextButton {
                        required property var modelData
                        required property int index
                        text: modelData.title
                        opacity: win.pageIndex === index ? 1 : 0.6
                        onClicked: win.pageIndex = index
                    }
                }
            }

            Page {
                index: 0
                Group {
                    title: "Gaps"
                    SliderRow { key: "gapsIn"; title: "Between windows"; to: 40 }
                    SliderRow { key: "gapsOut"; title: "Screen edges"; to: 80 }
                }
                Group {
                    title: "Border"
                    SliderRow { key: "borderSize"; title: "Thickness"; to: 10 }
                    SliderRow { key: "rounding"; title: "Rounded corners"; to: 30 }
                }
                Group {
                    title: "Inactive windows"
                    SwitchRow { key: "dimInactive"; title: "Darken" }
                    SliderRow { key: "dimStrength"; title: "Darkness"; to: 0.6; step: 0.01; percent: true; enabled: Store.value("dimInactive") }
                }
                Group {
                    title: "Shadow"
                    SwitchRow { key: "shadow"; title: "Active window shadow" }
                    SliderRow { key: "shadowRange"; title: "Size"; to: 80; enabled: Store.value("shadow") }
                }
            }

            Page {
                index: 1
                Group {
                    title: "Background"
                    preview: "control-center"
                    SwitchRow { key: "panelFollowWallpaper"; title: "Follow the wallpaper" }
                    SliderRow { key: "panelDim"; title: "Strength"; from: 0.1; to: 1; step: 0.05; percent: true }
                    SliderRow { key: "panelCenterDim"; title: "Strength, centered"; from: 0.1; to: 1; step: 0.05; percent: true }
                }
                Group {
                    title: "Details"
                    preview: "control-center"
                    SliderRow { key: "panelTileDim"; title: "Tiles and fields"; to: 1; step: 0.05; percent: true }
                    SliderRow { key: "panelOutline"; title: "Outline"; to: 1; step: 0.05; percent: true }
                    SliderRow { key: "panelHighlight"; title: "Selection"; from: 0.1; to: 1; step: 0.02; percent: true }
                }
                Group {
                    title: "Animation"
                    preview: "control-center"
                    SliderRow { key: "panelOpenMs"; title: "Opening"; from: 50; to: 600; step: 10; unit: " ms" }
                    SliderRow { key: "panelCloseMs"; title: "Closing"; from: 50; to: 600; step: 10; unit: " ms" }
                }
                Group {
                    title: "Launcher"
                    preview: "launcher"
                    SliderRow { key: "launcherZoom"; title: "Zoom"; from: 1; to: 1.8; step: 0.1; unit: " ×" }
                    SliderRow { key: "launcherColumns"; title: "Columns"; from: 3; to: 6; unit: "" }
                    SliderRow { key: "launcherRows"; title: "Rows"; from: 3; to: 8; unit: "" }
                }
            }
        }
    }
}
