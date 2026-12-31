// Look shared by every panel: a change here applies to all of them.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    // Settings
    // @config Panel style: Opening and closing speed
    readonly property int openMs: 200
    readonly property int closeMs: 150
    // @config Panel style: Gap and outline
    readonly property int gap: 6 // space with the screen edges (windows: 12)
    readonly property int outlineWidth: 1
    readonly property real outlineOpacity: 0.45 // visibility of the outline, 0 to 1
    // @config Panel style: Selection strength
    readonly property real highlight: 0.34 // strength of the selection, 0 to 1
    // @config Panel style: Background darkness
    readonly property real backgroundDim: 0.85 // darkness over the wallpaper, or strength of the gray, 0 to 1
    readonly property real backgroundDimCenter: 0.45 // same, for the launcher and the wallpapers
    readonly property real fieldDim: 0.5 // tiles and text fields, 0 to 1
    // @config Panel style: Fonts
    readonly property string fontFamily: "Fira Sans"
    readonly property string iconFamily: "FiraCode Nerd Font"

    signal panelHidden // see SlidePanel.qml
    property var rightPanel: null // open panel at the top right
    readonly property int rightWidth: rightPanel ? rightPanel.implicitWidth - (rightPanel.fromRight ? gap : 0) : 0

    function focusedScreen() {
        const m = Hyprland.focusedMonitor;
        return m ? Quickshell.screens.find(x => x.name === m.name) ?? null : null;
    }

    // @config Panel style: Colors
    readonly property color surface: "#131315"
    readonly property color primary: "#c0c6d5"
    readonly property color on_primary: "#2a313c"
    readonly property color on_surface: "#e4e2e3"
    readonly property color error: "#ffb4ab"
    readonly property color selection: Qt.alpha(primary, highlight)
    readonly property color field: Qt.alpha(surface, fieldDim)
    readonly property color outline: Qt.alpha(primary, outlineOpacity)

    // Background: the blurred wallpaper (../wallpapers/wall.sh), or a translucent gray. Hyprland blurs what is
    // behind the gray: see the layer rule in ../hyprland.lua
    // @config Panel style: Follow the wallpaper
    readonly property bool followWallpaper: false
    readonly property color gray: Qt.hsla(0, 0, surface.hslLightness + (surface.hslLightness < 0.5 ? 0.06 : 0), 1)
    readonly property string wallpaper: Quickshell.env("HOME") + "/.local/state/hypr-custom/wallpaper/blurred.png"
    readonly property string wallpaperSource: "file://" + wallpaper + "?" + wallpaperVersion
    property int wallpaperVersion: 0
    FileView {
        path: root.wallpaper
        preload: false
        watchChanges: true
        onFileChanged: wallpaperDelay.restart()
    }
    // The image is written in several steps
    Timer { id: wallpaperDelay; interval: 1000; onTriggered: root.wallpaperVersion++ }
}
