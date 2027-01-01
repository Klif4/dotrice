-- SUPER + H: config menu (Config.qml), also "Hypr Settings" in the launcher
hl.bind(
    mainMod .. " + H",
    hl.dsp.exec_cmd("quickshell -p ~/.config/hypr-custom-rice/panels ipc call config toggle"),
    { description = "Open Hypr Settings" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "config-panel" }, no_anim = true })
