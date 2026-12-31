// Window of a panel: slides down from the top of the screen (or in from the right
// edge with fromRight), blurred wallpaper
// behind, thin outline, closed by a click outside.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: win

    required property string layerName // used by the rules in hyprland.lua
    required property bool shown
    required property real boxHeight
    property real boxWidth: width - (fromRight ? Style.gap : 0) // narrower than the window: stays centered in it
    property bool centered: false // top center instead of top right
    property bool middle: false // slides down to the middle of the screen (with centered)
    property bool fromRight: false // slides in from the right edge (not with centered)
    property bool animateHeight: false
    property bool takesKeyboard: true
    property var grabWindows: [win] // a click elsewhere closes the panel
    property real dim: centered ? Style.backgroundDimCenter : Style.backgroundDim
    default property alias content: frame.data
    signal dismissed // click outside

    // Space left above the open panel
    readonly property real topGap: middle ? Math.round(((screen?.height ?? 0) - boxHeight) / 2) : Style.gap

    // 0 = hidden past the screen edge, 1 = fully open
    property real slide: shown ? 1 : 0
    Behavior on slide {
        NumberAnimation {
            duration: win.shown ? Style.openMs : Style.closeMs
            easing.type: win.shown ? Easing.OutCubic : Easing.InCubic
        }
    }

    function toFocusedScreen() {
        const s = Style.focusedScreen();
        if (s)
            screen = s;
    }

    visible: shown || slide > 0
    color: "transparent"
    anchors { top: true; right: !centered }
    margins.right: centered || fromRight ? 0 : Style.gap // fromRight: the gap is inside the window
    mask: Region { item: frame } // around the panel, clicks go through
    exclusiveZone: 0 // stays below a status bar, reserves no space

    WlrLayershell.namespace: layerName
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown && takesKeyboard ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // When another panel has just left the screen, Hyprland gives the keyboard to
    // the window below: the open panel takes it again
    onVisibleChanged: if (!visible) Style.panelHidden()
    onShownChanged: {
        if (centered)
            return;
        if (shown)
            Style.rightPanel = win;
        else if (Style.rightPanel === win)
            Style.rightPanel = null;
    }
    Connections {
        target: Style
        function onPanelHidden() { if (win.shown && win.takesKeyboard) regrab.start(); }
    }
    Timer { id: regrab; interval: 30 }

    // Takes the keyboard while open; a click outside closes the panel
    HyprlandFocusGrab {
        windows: win.grabWindows
        active: win.shown && win.takesKeyboard && !regrab.running
        onCleared: win.dismissed()
    }

    Rectangle {
        id: frame
        width: win.boxWidth
        height: win.boxHeight
        x: win.fromRight ? parent.width * (1 - win.slide) : (parent.width - width) / 2
        y: win.fromRight ? win.topGap : -height + (height + win.topGap) * win.slide
        clip: true
        color: Style.followWallpaper ? Style.surface : "transparent" // while the image loads
        Behavior on height {
            enabled: win.animateHeight && win.slide === 1
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        Backdrop { // as large as the window: the image keeps its size
            x: win.fromRight ? 0 : -frame.x
            width: win.fromRight ? parent.width : win.width
            height: win.implicitHeight - win.topGap + Style.gap
            dim: win.dim
        }
        Rectangle { // thin outline, above everything
            z: 1
            anchors.fill: parent
            color: "transparent"
            border.color: Style.outline
            border.width: Style.outlineWidth
        }
    }
}
