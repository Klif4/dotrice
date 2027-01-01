-- SUPER + CTRL + K: list of all the shortcuts (Shortcuts.qml)
hl.bind(
    mainMod .. " + CTRL + K",
    hl.dsp.exec_cmd("quickshell -p ~/.config/hypr-custom-rice/panels ipc call shortcuts toggle"),
    { description = "Show all shortcuts" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "shortcuts-panel" }, no_anim = true })
