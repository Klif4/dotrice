-- SUPER + W: wallpaper selector (Wallpapers.qml)
-- instead of the ML4W window, which opens as a fallback if the panel does not respond.
-- The old ML4W shortcut (SUPER + CTRL + W) is disabled.
-- @config Shortcuts: Wallpapers
hl.unbind(mainMod .. " + CTRL + W")
hl.bind(
    mainMod .. " + W",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call wallpaper toggle || ~/.config/ml4w/scripts/ml4w-wallpaper-app"),
    { description = "Open wallpaper selector" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "wallpaper-panel" }, no_anim = true })
