-- SUPER + CTRL + K: list of all the shortcuts (Shortcuts.qml)
-- instead of ML4W's rofi menu, which opens as a fallback if the panel does not respond
-- @config Shortcuts: Shortcuts list
hl.unbind(mainMod .. " + CTRL + K")
hl.bind(
    mainMod .. " + CTRL + K",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call shortcuts toggle || ~/.config/hypr/scripts/keybindings.sh"),
    { description = "Show all shortcuts" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "shortcuts-panel" }, no_anim = true })
