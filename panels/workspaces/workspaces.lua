local mainMod = "SUPER"

-- SUPER + TAB: workspaces view (Workspaces.qml)
-- instead of the ML4W view, which opens as a fallback if the panel does not respond.
-- The layout per screen is read from Hyprland: see place_workspaces() in hyprland/screens/screens.lua.
hl.unbind(mainMod .. " + Tab")
hl.bind(
    mainMod .. " + Tab",
    hl.dsp.exec_cmd("quickshell -p ~/.config/panels ipc call workspaces toggle || qs -p ~/.config/quickshell/overview ipc call overview toggle"),
    { description = "Open the workspaces view" }
)

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "workspaces-panel" }, no_anim = true })
hl.layer_rule({ match = { namespace = "workspace-osd" }, no_anim = true })
