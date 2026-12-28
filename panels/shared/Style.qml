// Look shared by every panel: a change here applies to all of them.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    // Settings
    readonly property int openMs: 200
    readonly property int closeMs: 150
    readonly property int gap: 6 // space with the screen edges (windows: 12)
    readonly property int outlineWidth: 1
    readonly property real outlineOpacity: 0.45 // visibility of the outline, 0 to 1
    readonly property real highlight: 0.34 // strength of the selection, 0 to 1
    readonly property real backgroundDim: 0.5 // darkness over the wallpaper, 0 to 1
    readonly property real backgroundDimCenter: 0.6 // same, for the launcher and the wallpapers
    readonly property real fieldDim: 0.5 // tiles and text fields, 0 to 1
    readonly property string fontFamily: "Fira Sans"
    readonly property string iconFamily: "FiraCode Nerd Font"

    signal panelHidden // see SlidePanel.qml
    property var rightPanel: null // open panel at the top right
    readonly property int rightWidth: rightPanel ? rightPanel.implicitWidth - (rightPanel.fromRight ? gap : 0) : 0

    function focusedScreen() {
        const m = Hyprland.focusedMonitor;
        return m ? Quickshell.screens.find(x => x.name === m.name) ?? null : null;
    }

    // Colors of the current theme
    readonly property color surface: colors.surface
    readonly property color primary: colors.primary
    readonly property color on_primary: colors.on_primary
    readonly property color on_surface: colors.on_surface
    readonly property color error: colors.error
    readonly property color selection: Qt.alpha(primary, highlight)
    readonly property color field: Qt.alpha(surface, fieldDim)
    readonly property color outline: Qt.alpha(primary, outlineOpacity)

    FileView {
        path: Quickshell.env("HOME") + "/.config/ml4w/colors/colors.json"
        watchChanges: true
        onFileChanged: reload()
        JsonAdapter {
            id: colors
            property string surface: "#131315"
            property string primary: "#c0c6d5"
            property string on_primary: "#2a313c"
            property string on_surface: "#e4e2e3"
            property string error: "#ffb4ab"
        }
    }

    // Fixed background: a copy of ML4W's blurred wallpaper of 2026-12-23. To follow the wallpaper again:
    // Quickshell.env("HOME") + "/.cache/ml4w/hyprland-dotfiles/blurred_wallpaper.png"
    readonly property string wallpaper: Quickshell.shellPath("shared/background.png")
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
