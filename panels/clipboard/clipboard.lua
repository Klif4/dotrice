-- SUPER + V: clipboard history (Clipboard.qml)
-- @config Shortcuts: Clipboard
hl.bind(
    mainMod .. " + V",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call clipboard toggle"),
    { description = "Open clipboard manager" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "clipboard-panel" }, no_anim = true })
