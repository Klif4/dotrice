-- SUPER + CTRL + C: calendar (Calendar.qml)
-- instead of the ML4W calendar, which opens as a fallback if the panel does not respond
-- @config Shortcuts: Calendar
hl.unbind(mainMod .. " + CTRL + C")
hl.bind(
    mainMod .. " + CTRL + C",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call calendar toggle || qs ipc call calendar toggle"),
    { description = "Open the calendar" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "calendar-panel" }, no_anim = true })
