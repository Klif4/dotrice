-- Programs started with the session. After a change: log out and back in.
-- The panels are started in panels/hyprland.lua, the keyboard lights in their own folder.
-- Bluetooth (blueman) starts by itself: /etc/xdg/autostart.

local here = os.getenv("HOME") .. "/.config/hypr-custom/"

-- @config System: Programs started at login
hl.on("hyprland.start", function()
    -- Tells systemd that the session is ready: without it, no screen sharing.
    -- Then the password window of the apps that need admin rights.
    hl.exec_cmd("uwsm finalize QS_ICON_THEME; systemctl --user start hyprpolkitagent")

    hl.exec_cmd("awww-daemon")                                   -- wallpaper, puts the last one back
    hl.exec_cmd(here .. "panels/wallpapers/wall.sh restore")     -- ... on the screens it does not know
    hl.exec_cmd(here .. "gtk/apply.sh")                          -- look of the GTK apps, mouse pointer
    hl.exec_cmd("hypridle")                                      -- lock and sleep: ../session/hypridle.conf
    hl.exec_cmd("wl-paste --watch cliphist store")               -- clipboard history
    hl.exec_cmd("pidof nm-applet || nm-applet --indicator")      -- passwords of the networks and VPNs
    hl.exec_cmd(here .. "hyprland/startup/low-battery.sh")
end)
