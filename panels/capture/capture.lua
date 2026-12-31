-- PRINT SCREEN: select an area right away, copied to the clipboard (no panel, no delay, no file)
-- @config Shortcuts: Screenshot
hl.bind(
    "PRINT",
    hl.dsp.exec_cmd("~/.config/panels/capture/shot.sh take area copy"),
    { description = "Copy a selected area" }
)

-- SUPER + PRINT SCREEN: screenshot panel (Screenshot.qml)
-- instead of ML4W's rofi menu, which opens as a fallback if the panel does not respond
hl.unbind(mainMod .. " + PRINT")
hl.bind(
    mainMod .. " + PRINT",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call screenshot toggle || ~/.config/hypr/scripts/screenshot.sh"),
    { description = "Open the screenshot panel" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "screenshot-panel" }, no_anim = true })
