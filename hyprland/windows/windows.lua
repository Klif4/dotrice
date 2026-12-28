-- Windows: maximize, close, and rules (tiled / floating).

local mainMod = "SUPER"

-- SUPER + RETURN: maximize instead of the terminal
hl.unbind(mainMod .. " + RETURN")
hl.bind(
    mainMod .. " + RETURN",
    hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }),
    { description = "Toggle Maximize Window" }
)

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

-- Settings windows tiled instead of floating
-- (overrides the float = true rules of conf/ml4w.lua: the last rule wins).
-- dotfiles-floating = ML4W terminals: updates, Wi-Fi (ml4w-network), system info.
-- ML4W's size / center / pin are ignored when the window is tiled.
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

-- Bitwarden extension pop-ups (unlock, passkey) floating instead of tiled
-- The class contains the ID of the Bitwarden extension in Brave.
hl.window_rule({
    name   = "custom-bitwarden-floating",
    match  = { class = "^brave-nngceckbapebfimnlniiiahkandclblb-.*$" },
    float  = true,
    center = true,
    size   = "480 660",
})
