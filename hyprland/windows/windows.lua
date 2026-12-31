-- Windows: maximize, close, and rules (tiled / floating).

-- @config Windows: General behavior
hl.config({
    general = { resize_on_border = true }, -- drag a border with the mouse to resize
    dwindle = { preserve_split = true },
    binds = { allow_workspace_cycles = true },
    misc = {
        initial_workspace_tracking = 1, -- an app opens on the workspace it was started from
        on_focus_under_fullscreen  = 1,
        allow_session_lock_restore = true, -- the lock screen can restart if it crashes
    },
})

-- @config Windows: Maximize
-- SUPER + RETURN: maximize.
-- In scrolling, Hyprland restores the column width but not the view position (the
-- window ends up on the left): remember where the window was, then slide it back.
local maximizedFrom = {} -- window address -> { x, workspace } before maximizing

-- Un-maximizing: "move" below changes the focus for an instant. No border fade
-- meanwhile, or the borders would flash.
local function pause_border_fade()
    hl.animation({ leaf = "border", enabled = false })
    hl.timer(function()
        -- same as animations.lua
        hl.animation({ leaf = "border", enabled = true, speed = 10, bezier = "default" })
    end, { timeout = 250, type = "oneshot" })
end

local function toggle_maximize()
    local win = hl.get_active_window()
    if not win then return end
    local address = win.address
    local scrolling = not win.floating and win.workspace and win.workspace.tiled_layout == "scrolling"

    if win.fullscreen == 0 then
        maximizedFrom[address] = scrolling and { x = win.at.x, workspace = win.workspace.id } or nil
    else
        pause_border_fade()
    end
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))

    win = hl.get_active_window()
    if not win or win.address ~= address or win.fullscreen ~= 0 then return end
    local from = maximizedFrom[address]
    maximizedFrom[address] = nil
    if not from or not scrolling or win.workspace.id ~= from.workspace then return end

    local delta = math.floor(from.x - win.at.x + 0.5)
    if delta == 0 then return end
    hl.dispatch(hl.dsp.layout(string.format("move %+d", delta)))
    -- "move" focuses the column at the center: give the focus back to the window,
    -- without moving the mouse
    local noWarps = hl.get_config("cursor.no_warps")
    hl.config({ cursor = { no_warps = true } })
    hl.dispatch(hl.dsp.focus({ window = "address:" .. address }))
    hl.config({ cursor = { no_warps = noWarps } })
end

hl.bind(mainMod .. " + RETURN", toggle_maximize, { description = "Toggle Maximize Window" })

-- @config Shortcuts: Windows, focus / move / resize
for _, d in ipairs({
    { key = "left",  swap = "l", x = -100, y = 0,    resize = "Reduce window width" },
    { key = "right", swap = "r", x = 100,  y = 0,    resize = "Increase window width" },
    { key = "up",    swap = "u", x = 0,    y = -100, resize = "Reduce window height" },
    { key = "down",  swap = "d", x = 0,    y = 100,  resize = "Increase window height" },
}) do
    -- SUPER + arrow: move the focus
    hl.bind(mainMod .. " + " .. d.key, hl.dsp.focus({ direction = d.key }), { description = "Move focus " .. d.key })

    -- SUPER + ALT + arrow: swap with the next window
    hl.bind(
        mainMod .. " + ALT + " .. d.key,
        hl.dsp.window.swap({ direction = d.swap }),
        { description = "Swap tiled window " .. d.key }
    )

    -- SUPER + SHIFT + arrow: resize, repeats while held
    hl.bind(
        mainMod .. " + SHIFT + " .. d.key,
        hl.dsp.window.resize({ x = d.x, y = d.y, relative = true }),
        { repeating = true, description = d.resize }
    )
end

-- SUPER + left / right click: move / resize with the mouse
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Move window with the mouse" })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Resize window with the mouse" })

-- @config Shortcuts: Close a window
-- SUPER + Q: close the window
hl.bind(mainMod .. " + Q", hl.dsp.window.close(), { description = "Close active window" })

-- SUPER + SHIFT + Q: stop the whole app (every window of the same process)
hl.bind(mainMod .. " + SHIFT + Q", function()
    local win = hl.get_active_window()
    -- never 0, 1 or -1: "kill -1" would stop the whole session
    if win and win.pid and win.pid > 1 then hl.exec_cmd("kill " .. math.floor(win.pid)) end
end, { description = "Quit active window and all open instances" })

-- @config Shortcuts: Close the windows of a workspace
-- SUPER + CTRL + Q: close all windows of the workspace except the focused one
hl.bind(
    mainMod .. " + CTRL + Q",
    hl.dsp.exec_cmd("~/.config/hypr-custom/hyprland/windows/kill-workspace.sh --others"),
    { description = "Close all windows in workspace except focused" }
)

-- SUPER + CTRL + SHIFT + Q: close all windows of the workspace
hl.bind(
    mainMod .. " + CTRL + SHIFT + Q",
    hl.dsp.exec_cmd("~/.config/hypr-custom/hyprland/windows/kill-workspace.sh --all"),
    { description = "Close all windows in workspace" }
)

-- SUPER + CTRL + left / right: previous / next workspace of the active screen
-- (r-1 / r+1: relative to the screen, empty workspaces included)
-- hl.bind(
--     mainMod .. " + CTRL + left",
--     hl.dsp.focus({ workspace = "r-1" }),
--     { description = "Previous workspace on current monitor" }
-- )
-- hl.bind(
--     mainMod .. " + CTRL + right",
--     hl.dsp.focus({ workspace = "r+1" }),
--     { description = "Next workspace on current monitor" }
-- )

-- @config Windows: Tiled instead of floating
-- Settings windows always tiled
-- dotfiles-floating = ML4W terminals: updates, Wi-Fi (ml4w-network), system info.
local tiledApps = {
    [[org\.pulseaudio\.pavucontrol]],        -- sound
    [[blueman-manager]],                     -- Bluetooth
    [[nm-connection-editor]],                -- network connections
    [[dotfiles-floating]],                   -- updates, Wi-Fi, system info
    [[nwg-look]],                            -- GTK theme
    [[nwg-displays]],                        -- screens
    [[io\.missioncenter\.MissionCenter]],    -- system monitor
    [[io\.github\.bluemancz\.hyprmod]],      -- Hyprland settings
    [[org\.gnome\.Calculator]],              -- calculator
}
hl.window_rule({
    name  = "custom-settings-tiled",
    match = { class = "^(" .. table.concat(tiledApps, "|") .. ")$" },
    float = false,
})

-- @config Windows: Bitwarden pop-ups
-- Bitwarden extension pop-ups (unlock, passkey) floating instead of tiled
-- The class contains the ID of the Bitwarden extension in Brave.
hl.window_rule({
    name   = "custom-bitwarden-floating",
    match  = { class = "^brave-nngceckbapebfimnlniiiahkandclblb-.*$" },
    float  = true,
    center = true,
    size   = "480 660",
})

-- @config Windows: Video pop-out (picture-in-picture)
-- Floating, on every workspace, without taking the focus
hl.window_rule({
    name  = "custom-picture-in-picture",
    match = { title = [[^([Pp]icture[-\s]?[Ii]n[-\s]?[Pp]icture)(.*)$]] },
    float = true,
    pin   = true,
    focus_on_activate = false,
    no_initial_focus  = true,
    suppress_event    = "activate",
})

-- @config Windows: Screen sharing and file choosers
hl.window_rule({
    name   = "custom-share-picker",
    match  = { class = "hyprland-share-picker" },
    float  = true,
    pin    = true,
    center = true,
    size   = "600 400",
})
hl.window_rule({
    name  = "custom-file-chooser",
    match = { class = "xdg-desktop-portal-gtk" },
    float = true,
    size  = "800 600",
})
