-- PRINT SCREEN: select an area right away, copied to the clipboard (no panel, no delay, no file)
hl.bind(
    "PRINT",
    hl.dsp.exec_cmd("~/.config/hypr-custom-rice/panels/capture/shot.sh take area copy"),
    { description = "Copy a selected area" }
)

-- SUPER + PRINT SCREEN: screenshot panel (Screenshot.qml)
hl.bind(
    mainMod .. " + PRINT",
    hl.dsp.exec_cmd("quickshell -p ~/.config/hypr-custom-rice/panels ipc call screenshot toggle"),
    { description = "Open the screenshot panel" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "screenshot-panel" }, no_anim = true })
