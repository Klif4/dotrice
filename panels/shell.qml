// All the panels, in one program. Started by hyprland.lua:
//   quickshell -p ~/.config/panels
// Open or close one (control-center | clipboard | screenshot | launcher | wallpaper | notifications | workspaces | pomodoro | calendar | note | shortcuts | usage | system | config):
//   quickshell -p ~/.config/panels ipc call launcher toggle
//
// One folder per panel: its .qml, its commands, and a .lua with its shortcut and rules.
// shared/           used by every panel
//   Style.qml       look: colors, outline, darkness, fonts, speed
//   SlidePanel.qml  their window: slide, background, outline, click outside
//   Backdrop.qml, Label.qml  small pieces
// vaults/           Obsidian list of the launcher (no panel of its own)
// workspaces/WorkspaceOsd.qml  workspace number in the center, shown at every change (no ipc)
// audio/AudioOsd.qml  volume, microphone or sound muted / unmuted, shown at every change (no ipc)
// hyprland.lua      loads the .lua of each folder and starts the panels

import Quickshell
import "audio"
import "calendar"
import "capture"
import "clipboard"
import "config"
import "control-center"
import "launcher"
import "notes"
import "notifications"
import "pomodoro"
import "shortcuts"
import "system"
import "usage"
import "wallpapers"
import "workspaces"

// @config System: Started panels
ShellRoot {
    Notifications { id: notifications }
    ControlCenter { notifications: notifications }
    Clipboard {}
    Screenshot {}
    Launcher {}
    Wallpapers {}
    Workspaces {}
    Pomodoro {}
//    Calendar {}
    Note {}
    Shortcuts {}
    Config {}
    Usage {}
    SystemMonitor {}
    WorkspaceOsd {}
    AudioOsd {}
}
