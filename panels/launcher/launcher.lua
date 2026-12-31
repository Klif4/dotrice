-- SUPER + CTRL + ENTER: application launcher (Launcher.qml)
-- @config Shortcuts: Launcher
hl.bind(
    mainMod .. " + CTRL + RETURN",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call launcher toggle"),
    { description = "Open application launcher" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "app-launcher" }, no_anim = true })
