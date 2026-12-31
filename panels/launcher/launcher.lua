-- SUPER + CTRL + ENTER: application launcher (Launcher.qml)
-- instead of ML4W's rofi menu, which opens as a fallback if the panel does not respond
-- @config Shortcuts: Launcher
hl.unbind(mainMod .. " + CTRL + RETURN")
hl.bind(
    mainMod .. " + CTRL + RETURN",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call launcher toggle || ~/.config/hypr/scripts/launcher.sh"),
    { description = "Open application launcher" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "app-launcher" }, no_anim = true })
