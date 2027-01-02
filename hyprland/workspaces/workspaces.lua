-- Workspaces: go to one, send a window to one.
-- The wheel is in scrolling.lua, the overview (SUPER + TAB) in panels/workspaces/,
-- the drawers of the apps in special-workspaces/.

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
