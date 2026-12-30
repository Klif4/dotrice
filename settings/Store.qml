// Values of the settings: defaults.json, then ../settings.json on top.
// ../settings.json only holds what differs from the defaults.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property var defaults: JSON.parse(defaultsFile.text())
    property var changed: ({})
    property string problem: ""
    property bool broken: false // unreadable settings.json: never overwritten

    function value(key) { return changed[key] ?? defaults[key]; }
    function isChanged(key) { return changed[key] !== undefined; }

    function set(key, value) {
        if (broken || value === root.value(key))
            return;
        const next = Object.assign({}, changed);
        if (value === defaults[key])
            delete next[key];
        else
            next[key] = value;
        changed = next;
        if (!saveDelay.running)
            saveDelay.start();
    }
    function reset(key) { set(key, defaults[key]); }
    function flush() { // before the app closes
        if (saveDelay.running) {
            saveDelay.stop();
            save();
        }
    }
    function save() { file.setText(JSON.stringify(changed, null, 4) + "\n"); }

    // While a slider moves: one write every 50 ms at most
    Timer { id: saveDelay; interval: 50; onTriggered: root.save() }

    FileView {
        id: defaultsFile
        path: Quickshell.shellPath("defaults.json")
        blockLoading: true
    }
    FileView {
        id: file
        path: Quickshell.shellPath("../settings.json")
        blockLoading: true
        blockWrites: true
        printErrors: false // missing until the first change
        watchChanges: true // changed by hand
        onFileChanged: if (!saveDelay.running) reload()
        onLoaded: {
            if (saveDelay.running)
                return;
            try {
                root.changed = JSON.parse(text());
                root.broken = false;
                root.problem = "";
            } catch (e) {
                root.broken = true;
                root.problem = "settings.json is not valid JSON: fix or delete it";
            }
        }
        onLoadFailed: { // no file: nothing changed
            root.changed = {};
            root.broken = false;
            root.problem = "";
        }
        onSaved: root.apply()
        onSaveFailed: root.problem = "Cannot write settings.json"
    }

    // Hyprland runs appearance.lua again, which reads the files
    property bool applyAgain: false
    function apply() {
        if (hyprland.running)
            applyAgain = true;
        else
            hyprland.running = true;
    }
    Process {
        id: hyprland
        command: ["hyprctl", "eval", 'dofile(os.getenv("HOME") .. "/.config/hypr-custom/hyprland/appearance/appearance.lua")']
        stdout: StdioCollector { id: answer }
        onExited: code => {
            root.problem = code === 0 ? "" : "Hyprland: " + answer.text.trim();
            if (root.applyAgain) {
                root.applyAgain = false;
                running = true;
            }
        }
    }
}
