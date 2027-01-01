// Look shared by every panel: a change here applies to all of them.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    // The settings of settings/*.conf, for every panel: Style.settings.launcher_size...
    // Written by settings/apply.py, read again at each change.
    property var settings: JSON.parse(settingsFile.text())
    FileView {
        id: settingsFile
        path: Quickshell.env("HOME") + "/.local/state/hypr-custom-rice/settings/settings.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.settings = JSON.parse(text());
            } catch (e) {} // half written: the next change comes right after
        }
    }

    readonly property int openMs: settings.panel_opening
    readonly property int closeMs: openMs * 0.75
    // Gap and outline
    readonly property int gap: 6 // space with the screen edges (windows: 12)
    readonly property int outlineWidth: 1
    readonly property real outlineOpacity: 0.45 // visibility of the outline, 0 to 1
    // Selection strength
    readonly property real highlight: 0.34 // strength of the selection, 0 to 1
    // Background darkness
    readonly property real backgroundDim: settings.panel_darkness / 100 // darkness over the wallpaper, or strength of the gray, 0 to 1
    readonly property real backgroundDimCenter: backgroundDim * 0.75 // same, for the launcher and the wallpapers
    readonly property real fieldDim: 0.5 // tiles and text fields, 0 to 1
    // Fonts
    readonly property string fontFamily: settings.panel_font
    readonly property string iconFamily: "FiraCode Nerd Font"

    signal panelHidden // see SlidePanel.qml
    property var rightPanel: null // open panel at the top right
    readonly property int rightWidth: rightPanel ? rightPanel.implicitWidth - (rightPanel.fromRight ? gap : 0) : 0

    function focusedScreen() {
        const m = Hyprland.focusedMonitor;
        return m ? Quickshell.screens.find(x => x.name === m.name) ?? null : null;
    }

    // Colors
    readonly property color surface: settings.background
    readonly property color primary: settings.accent
    readonly property color on_primary: settings.on_accent
    readonly property color on_surface: settings.text
    readonly property color error: settings.error
    readonly property color selection: Qt.alpha(primary, highlight)
    readonly property color field: Qt.alpha(surface, fieldDim)
    readonly property color outline: Qt.alpha(primary, outlineOpacity)

    // Background: the blurred wallpaper (../wallpapers/wall.sh), or a translucent gray. Hyprland blurs what is
    // behind the gray: see the layer rule in ../hyprland.lua
    // Follow the wallpaper
    readonly property bool followWallpaper: false
    readonly property color gray: Qt.hsla(0, 0, surface.hslLightness + (surface.hslLightness < 0.5 ? 0.06 : 0), 1)
    readonly property string wallpaper: Quickshell.env("HOME") + "/.local/state/hypr-custom-rice/wallpaper/blurred.png"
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
