-- Hyprland side of the panels: loads the shortcuts and rules of each one, and starts them.
-- Loaded by ../hyprland.lua. After a change here: hyprctl reload

local root = os.getenv("HOME") .. "/.config/hypr-custom-rice/panels/"

-- Each panel loads on its own: an error in one does not block the others.
for _, name in ipairs({
    "control-center",
    "clipboard",
    "capture",
    "launcher",
    "wallpapers",
    "notes",
    "notifications",
    "workspaces",
    "audio",
    "pomodoro",
    "usage",
    "system",
    "shortcuts",
    "config",
}) do
    local path = root .. name .. "/" .. name .. ".lua"
    local ok, err = pcall(dofile, path)
    if not ok then
        print("panel " .. name .. ": " .. tostring(err))
        hl.exec_cmd("notify-send -u critical 'Panel not loaded: " .. name .. "' 'Error in " .. path .. "'")
    end
end

-- Gray background of the panels: blurs what is behind them.
-- xray (only the wallpaper, or the windows too): settings/panels.conf
-- ignore_alpha: no blur in the empty parts of their windows.
hl.layer_rule({
    match = { namespace = "^(.*-panel|control-center|app-launcher|notification-popups)$" },
    blur = true,
    ignore_alpha = 0.05,
    xray = settings.panel_xray,
})

-- Start of the panels
hl.on("hyprland.start", function()
    hl.exec_cmd("quickshell -p ~/.config/hypr-custom-rice/panels")
end)
