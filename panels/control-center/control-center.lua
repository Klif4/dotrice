-- SUPER + A: control center, Wi-Fi / sound / microphone (ControlCenter.qml)
-- @config Shortcuts: Control center
hl.bind(
    mainMod .. " + A",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call control-center toggle"),
    { description = "Open the control center (Wi-Fi / output / microphone)" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "control-center" }, no_anim = true })
