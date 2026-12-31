-- SUPER + U: Claude usage (Usage.qml)
-- @config Shortcuts: Claude usage
hl.bind(
    mainMod .. " + U",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call usage toggle"),
    { description = "Open Claude usage" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "usage-panel" }, no_anim = true })
