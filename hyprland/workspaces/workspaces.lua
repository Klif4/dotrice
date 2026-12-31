-- Workspaces: go to one, send a window to one, scratchpad.
-- The wheel is in scrolling.lua, the overview (SUPER + TAB) in panels/workspaces/.

-- @config Shortcuts: Workspaces 1 to 10
-- Top row of the French (AZERTY) keyboard, from 1 to 0
local keys = {
    "ampersand", "eacute", "quotedbl", "apostrophe", "parenleft",
    "minus", "egrave", "underscore", "ccedilla", "agrave",
}
for i, key in ipairs(keys) do
    -- SUPER + number: go to the workspace
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }), { description = "Focus workspace " .. i })

    -- SUPER + SHIFT + number: send the window there
    hl.bind(
        mainMod .. " + SHIFT + " .. key,
        hl.dsp.window.move({ workspace = i }),
        { description = "Move window to workspace " .. i }
    )
end

-- @config Shortcuts: Scratchpad
-- SUPER + S: show / hide the scratchpad
hl.bind(
    mainMod .. " + S",
    hl.dsp.workspace.toggle_special("scratchpad"),
    { description = "Toggle special workspace scratchpad" }
)

-- SUPER + SHIFT + S: send the window to the scratchpad, always tiled
hl.bind(mainMod .. " + SHIFT + S", function()
    local win = hl.get_active_window()
    if not win then return end
    if win.floating then hl.dispatch(hl.dsp.window.float({ action = "toggle" })) end
    hl.dispatch(hl.dsp.window.move({ workspace = "special:scratchpad" }))
end, { description = "Move window to the scratchpad" })
