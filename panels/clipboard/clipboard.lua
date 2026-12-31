-- SUPER + V: clipboard history (Clipboard.qml)
-- instead of ML4W's rofi menu, which opens as a fallback if the panel does not respond
-- @config Shortcuts: Clipboard
hl.unbind(mainMod .. " + V")
hl.bind(
    mainMod .. " + V",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call clipboard toggle || ~/.config/ml4w/scripts/ml4w-cliphist"),
    { description = "Open clipboard manager" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "clipboard-panel" }, no_anim = true })
