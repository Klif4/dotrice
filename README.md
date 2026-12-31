# hypr-custom

My layer on top of Hyprland and the ML4W dotfiles, organised by domain.

- `custom.lua`: entry point, loads every domain
- `hyprland/<domain>/`: how the desktop behaves (shortcuts, rules, scripts)
- `kitty/`: the terminal
- `gtk/`: colors, icons and font of the GTK apps (Nautilus...)
- `qt/`: look of the Qt apps (VLC...), written by the `qt6ct` program
- `panels/`: the Quickshell panels, one folder per panel (`.qml`, commands, `.lua` for its shortcut)
- `panels/shared/`: look and window shared by all the panels
- `panels/config/`: the config menu, "Hypr Settings" in the launcher: opens a setting in nvim, at the right line
- `install.sh`: creates the links

Not in the repo: the wallpapers (`~/Pictures/Wallpapers`), and the choices made in the wallpaper panel
with the pictures of the lock screen (`~/.local/state/hypr-custom/wallpaper`).

To add a setting to the config menu: a comment just above its lines, `-- @config Group: Title`
(`//` in QML, `#` in Python, shell, `.conf` and `.ini`, `/* */` in CSS). The groups are ordered in `panels/config/Config.qml`.

To add a panel: its folder, then one line in `panels/shell.qml` and one in `panels/hyprland.lua`.

## Required in ML4W's `~/.config/hypr/hyprland.lua`

Commented out, their settings are in this repo:

```lua
-- require("monitors")
-- require("conf.monitor")
-- require("conf.workspace")
-- require("input")
-- require("gestures")
-- require("colors")
-- require("conf.autostart")
-- require("conf.environment")
-- require("conf.window")
-- require("conf.decoration")
-- require("conf.layout")
-- require("conf.misc")
-- require("conf.windowrule")
-- require("conf.animation")
-- require("conf.ml4w")
-- require("conf.keybinding")
```

After the `conf.*` lines:

```lua
local f = io.open(os.getenv("HOME") .. "/.config/hypr/custom.lua", "r")
if f then
    f:close()
    require("custom")
end
```
