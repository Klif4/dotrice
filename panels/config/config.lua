-- Config menu (Config.qml): no shortcut, opened by "Hypr Settings" in the launcher.

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "config-panel" }, no_anim = true })
