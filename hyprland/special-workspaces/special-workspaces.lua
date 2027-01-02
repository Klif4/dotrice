-- Special workspaces: drawers that open over the current workspace.
-- The drawers of the apps (OBS...) are in settings/special-workspaces.conf.

-- One drawer per app
local function is_open(class)
    for _, win in ipairs(hl.get_windows()) do
        if win.class == class then return true end
    end
    return false
end

for name, app in pairs(settings.special_workspaces) do
    -- Every window of the app goes in its drawer, which opens to show it
    hl.window_rule({
        name  = "custom-special-" .. name,
        match = { class = "^" .. app.class:gsub("[^%w_-]", "\\%0") .. "$" },
        workspace = "special:" .. name,
        scrolling_width = 1.0, -- the full width of the screen
    })

    -- Never started twice: systemd-run refuses a name that is already running, and the
    -- key waits 5 s for the window (Brave apps: their command ends at once).
    -- KillMode=process: when the command ends, the app it has started stays open.
    local started = 0
    local start = "systemd-run --user --quiet --collect --expand-environment=no -p KillMode=process --unit=special-" .. name
        .. " -- sh -c '" .. app.command:gsub("'", [['\'']]) .. "'"

    hl.bind(mainMod .. " + " .. app.key, function()
        if is_open(app.class) then
            hl.dispatch(hl.dsp.workspace.toggle_special(name))
        elseif os.time() - started > 5 then
            started = os.time()
            hl.exec_cmd(start)
        end
    end, { description = "Open or toggle the special workspace " .. name })
end

-- Brave's "... is sharing a window / your screen" bar (Meet...)
-- Sent to a hidden workspace, without taking the focus: Brave cannot turn it off,
-- and its "Hide" button does nothing in Hyprland. Stop sharing from the site.
hl.window_rule({
    name  = "custom-sharing-bar-hidden",
    match = { title = [[^.* is sharing (your screen|a window).*$]] },
    workspace = "special:sharing-bar silent",
    no_initial_focus  = true,
    focus_on_activate = false,
    suppress_event    = "activate",
})
