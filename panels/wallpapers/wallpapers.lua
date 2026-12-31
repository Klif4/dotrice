-- SUPER + W: wallpaper selector (Wallpapers.qml)
-- @config Shortcuts: Wallpapers
hl.bind(
    mainMod .. " + W",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call wallpaper toggle"),
    { description = "Open wallpaper selector" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "wallpaper-panel" }, no_anim = true })
