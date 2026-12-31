-- Hyprland side of the panels: loads the shortcuts and rules of each one, and starts them.
-- Loaded by ../custom.lua. After a change here: hyprctl reload

local root = os.getenv("HOME") .. "/.config/panels/"

-- @config System: Loaded panels (shortcuts and rules)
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
    "calendar",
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

-- @config Panel style: Blur behind the panels
-- Gray background of the panels: blurs what is behind them (windows included: xray = false).
-- ignore_alpha: no blur in the empty parts of their windows.
hl.layer_rule({
    match = { namespace = "^(.*-panel|control-center|app-launcher|notification-popups)$" },
    blur = true,
    ignore_alpha = 0.05,
    xray = false,
})

-- Start "quickshell", not "qs": ml4w-autostart runs "killall qs".
hl.on("hyprland.start", function()
    hl.exec_cmd("quickshell -p ~/.config/panels")
end)
