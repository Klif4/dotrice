-- Session: lock the screen, reload the config.
-- Suspend, log out, restart and shut down are in the control center (SUPER + A).

-- @config Shortcuts: Lock and reload
-- SUPER + CTRL + L: lock the screen (only one hyprlock at a time)
hl.bind(mainMod .. " + CTRL + L", hl.dsp.exec_cmd("pidof hyprlock || hyprlock"), { description = "Lock Screen" })

-- SUPER + CTRL + R: reload the Hyprland config
hl.bind(mainMod .. " + CTRL + R", hl.dsp.exec_cmd("hyprctl reload"), { description = "Reload Hyprland configuration" })
