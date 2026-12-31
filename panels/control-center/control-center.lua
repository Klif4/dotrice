-- SUPER + A: control center, Wi-Fi / sound / microphone (ControlCenter.qml)
-- Old rofi menu kept: ~/.config/hypr-custom/hyprland/audio/audio-switch.sh
-- (it opens as a fallback if the panel does not respond)
-- @config Shortcuts: Control center
hl.bind(
    mainMod .. " + A",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call control-center toggle || ~/.config/hypr-custom/hyprland/audio/audio-switch.sh"),
    { description = "Open the control center (Wi-Fi / output / microphone)" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "control-center" }, no_anim = true })
