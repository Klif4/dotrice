-- Scrolling layout (per workspace) and mouse wheel.

local mainMod = "SUPER"

-- Scrolling is the default layout (overrides the dwindle of conf/windows/*.lua).
-- Columns narrower than half the screen: the next one always sticks out at the edge.
-- explicit_column_widths = steps used by SUPER + J / K
hl.config({
    general = { layout = "scrolling" },
    scrolling = {
        column_width = 0.45,
        explicit_column_widths = "0.3, 0.45, 0.6, 0.9",
    },
})

local function current_workspace()
    return hl.get_active_special_workspace() or hl.get_active_workspace()
end

local function is_scrolling()
    local ws = current_workspace()
    return ws ~= nil and ws.tiled_layout == "scrolling"
end

-- SUPER + R: switch the active workspace between dwindle and scrolling
-- (back to scrolling everywhere when the config is reloaded)
hl.bind(mainMod .. " + R", function()
    local ws = current_workspace()
    if not ws then return end
    local layout = is_scrolling() and "dwindle" or "scrolling"
    hl.workspace_rule({ workspace = ws.special and ws.name or tostring(ws.id), layout = layout })
    hl.exec_cmd("notify-send -t 1500 -h string:x-canonical-private-synchronous:layout 'Workspace " .. ws.name .. "' 'Layout: " .. layout .. "'")
end, { description = "Toggle scrolling layout on current workspace" })

-- SUPER + J / K: narrower / wider column in scrolling, togglesplit / swapsplit otherwise
hl.unbind(mainMod .. " + J")
hl.unbind(mainMod .. " + K")
hl.bind(mainMod .. " + J", function()
    hl.dispatch(hl.dsp.layout(is_scrolling() and "colresize -conf" or "togglesplit"))
end, { description = "Toggle split / narrower column (scrolling)" })
hl.bind(mainMod .. " + K", function()
    hl.dispatch(hl.dsp.layout(is_scrolling() and "colresize +conf" or "swapsplit"))
end, { description = "Swapsplit / wider column (scrolling)" })

-- SUPER + X: fit all columns on the screen (scrolling only)
hl.bind(mainMod .. " + X", function()
    if is_scrolling() then hl.dispatch(hl.dsp.layout("fit all")) end
end, { description = "Fit all columns on screen (scrolling)" })

-- SUPER + horizontal wheel: slide the view smoothly (scrolling only)
-- Many small steps, no notch dropped, and a spring that keeps its momentum
-- from one notch to the next (windowsMove = every window move / resize).
local slideStep = 150 -- px per notch: higher = faster
hl.config({ binds = { scroll_event_delay = 0 } })
hl.curve("slideSpring", { type = "spring", mass = 1, stiffness = 300, damping = 34.64 })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3, spring = "slideSpring" })
hl.bind(mainMod .. " + mouse_right", function()
    if is_scrolling() then hl.dispatch(hl.dsp.layout("move -" .. slideStep)) end
end, { description = "Slide view left (scrolling)" })
hl.bind(mainMod .. " + mouse_left", function()
    if is_scrolling() then hl.dispatch(hl.dsp.layout("move +" .. slideStep)) end
end, { description = "Slide view right (scrolling)" })

-- SUPER + vertical wheel: same as conf/keybindings/default.lua, but with its own
-- 300 ms limit, since scroll_event_delay is now 0
local wsWheelLocked = false
local function wheel_workspace(target)
    return function()
        if wsWheelLocked then return end
        wsWheelLocked = true
        hl.timer(function() wsWheelLocked = false end, { timeout = 300, type = "oneshot" })
        hl.dispatch(hl.dsp.focus({ workspace = target }))
    end
end
hl.unbind(mainMod .. " + mouse_down")
hl.unbind(mainMod .. " + mouse_up")
hl.bind(mainMod .. " + mouse_down", wheel_workspace("e+1"), { description = "Switch to next workspace" })
hl.bind(mainMod .. " + mouse_up",   wheel_workspace("e-1"), { description = "Switch to previous workspace" })
