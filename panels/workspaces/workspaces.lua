-- SUPER + TAB: windows of the current workspace, TAB again with SUPER still held: all the
-- workspaces (Workspaces.qml). Once SUPER is released, SUPER + TAB closes the view.
-- The ML4W view opens as a fallback if the panel does not respond.
-- The layout per screen is read from Hyprland: see place_workspaces() in hyprland/screens/screens.lua.
-- @config Shortcuts: Workspaces view
local panel = "quickshell -p ~/.config/panels ipc call workspaces "
local fallback = " || qs -p ~/.config/quickshell/overview ipc call overview toggle"
local again = false -- TAB already pressed since SUPER is down
hl.unbind(mainMod .. " + Tab")
hl.bind(mainMod .. " + Tab", function()
    hl.dispatch(hl.dsp.exec_cmd(panel .. (again and "next" or "toggle") .. fallback))
    again = true
end, { description = "Workspace view, again: all the workspaces" })

-- Same options as in keyboard-lights.lua: the other shortcuts keep working
for _, key in ipairs({ "Super_L", "Super_R" }) do
    hl.bind(key, function() again = false end,
        { non_consuming = true, transparent = true, ignore_mods = true, description = "Workspace view: new press of SUPER" })
end

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "workspaces-panel" }, no_anim = true })
hl.layer_rule({ match = { namespace = "workspace-osd" }, no_anim = true })
