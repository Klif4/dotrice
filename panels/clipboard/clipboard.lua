-- SUPER + V: clipboard history (Clipboard.qml)
hl.bind(
    mainMod .. " + V",
    hl.dsp.exec_cmd("quickshell -p ~/.config/hypr-custom-rice/panels ipc call clipboard toggle"),
    { description = "Open clipboard manager" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "clipboard-panel" }, no_anim = true })
