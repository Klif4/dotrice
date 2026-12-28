# hypr-custom

My layer on top of Hyprland and the ML4W dotfiles, organised by domain.

- `custom.lua`: entry point, loads every domain
- `hyprland/<domain>/`: how the desktop behaves (shortcuts, rules, scripts)
- `install.sh`: creates the links

The panels are still in `~/.config/panels`, in their own repository.

## Required in ML4W's `~/.config/hypr/hyprland.lua`

After the `conf.*` lines:

```lua
local f = io.open(os.getenv("HOME") .. "/.config/hypr/custom.lua", "r")
if f then
    f:close()
    require("custom")
end
```

At the very end (lid closed: turn eDP-1 off again after the hyprmoncfg rules):

```lua
if _G.apply_lid then _G.apply_lid() end
```
