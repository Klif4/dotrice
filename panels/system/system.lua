-- SUPER + M: system monitor (SystemMonitor.qml)
-- instead of ML4W's maximize, which is also on SUPER + ENTER
-- @config Shortcuts: System monitor
hl.unbind(mainMod .. " + M")
hl.bind(
    mainMod .. " + M",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call system toggle"),
    { description = "Open the system monitor" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "system-panel" }, no_anim = true })
