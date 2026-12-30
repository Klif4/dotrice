// Values chosen in the Settings app (../../settings), read again at every change.
//   Settings.get("panelDim")
// settings/defaults.json, then settings.json on top. An unreadable settings.json is ignored.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string folder: Quickshell.env("HOME") + "/.config/hypr-custom/"
    readonly property var defaults: JSON.parse(defaultsFile.text())
    property var changed: ({})

    function get(key) {
        const value = changed[key];
        return typeof value === typeof defaults[key] ? value : defaults[key];
    }

    FileView {
        id: defaultsFile
        path: root.folder + "settings/defaults.json"
        blockLoading: true
    }
    FileView {
        path: root.folder + "settings.json"
        blockLoading: true
        printErrors: false // missing until the first change
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.changed = JSON.parse(text()) ?? {};
            } catch (e) {
                root.changed = {};
            }
        }
        onLoadFailed: root.changed = {}
    }
}
