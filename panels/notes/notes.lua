-- SUPER + N: quick note, saved in the inbox of the Obsidian vault (Note.qml)
-- @config Shortcuts: Quick note
hl.bind(
    mainMod .. " + N",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call note toggle"),
    { description = "Write a quick note" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "note-panel" }, no_anim = true })
