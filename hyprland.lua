-- My Hyprland config: entry point.
-- Read by Hyprland through the link ~/.config/hypr/hyprland.lua.
-- After a change: hyprctl reload

-- @config Shortcuts: Main key
-- Main key of all the shortcuts. Not local: every domain and panel uses it.
mainMod = "SUPER"

local home = os.getenv("HOME")

-- Each domain loads on its own: an error in one does not block the others.
local function load_domain(name, path)
    local ok, err = pcall(require, path)
    if not ok then
        print(name .. ": " .. tostring(err))
        hl.exec_cmd("notify-send -u critical 'Hyprland: " .. name .. " not loaded' 'Error in " .. path .. "'")
    end
end

local function hyprland(domain)
    load_domain(domain, home .. "/.config/dotrice/hyprland/" .. domain .. "/" .. domain .. ".lua")
end

-- @config System: Loaded domains
hyprland("environment")
hyprland("apps")
hyprland("workspaces")
hyprland("animations")
hyprland("windows")
hyprland("scrolling")
hyprland("audio")
hyprland("input")
hyprland("keyboard-lights")
hyprland("appearance")
hyprland("screens")
hyprland("session")
hyprland("startup")

-- Quickshell panels: their shortcuts, layer rules and startup
load_domain("panels", home .. "/.config/panels/hyprland.lua")
