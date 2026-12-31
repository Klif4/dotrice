-- SUPER + P: Pomodoro timer (Pomodoro.qml)
-- @config Shortcuts: Pomodoro
hl.bind(
    mainMod .. " + P",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call pomodoro toggle"),
    { description = "Open the Pomodoro timer" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "pomodoro-panel" }, no_anim = true })
