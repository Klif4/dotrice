-- Scrolling layout and mouse wheel.

-- @config Windows: Layout and column widths
-- Scrolling is the default layout (overrides the dwindle of conf/windows/*.lua).
-- Columns narrower than half the screen: the next one always sticks out at the edge.
-- explicit_column_widths = steps used by SUPER + J / K
-- focus_fit_method = 0: the focused column is centered (1 = just brought into view).
-- No effect when all the columns fit on the screen: they are centered as a group.
-- focus_on_close = 2: closing a window goes back to the last used one. With centering,
-- the default (0) skips a column when closing the first or the last one.
-- fullscreen_on_one_column = false: a window alone keeps column_width instead of filling the screen.
-- wrap_focus = false: stop at the first / last column instead of looping.
hl.config({
    input = { focus_on_close = 2 },
    general = { layout = "scrolling" },
    scrolling = {
        column_width = 0.6,
        explicit_column_widths = "0.3, 0.45, 0.6, 0.9",
        focus_fit_method = 0,
        fullscreen_on_one_column = false,
        wrap_focus = false,
    },
})

local function current_workspace()
    return hl.get_active_special_workspace() or hl.get_active_workspace()
end

local function is_scrolling()
    local ws = current_workspace()
    return ws ~= nil and ws.tiled_layout == "scrolling"
end

-- @config Shortcuts: Columns
-- SUPER + J / K: narrower / wider column in scrolling, togglesplit / swapsplit otherwise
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

-- SUPER + horizontal wheel: previous / next column (scrolling only)
-- @config Windows: Horizontal wheel sensitivity
local columnNotches = 2 -- notches to change column: higher = less sensitive
local columnDelay = 50 -- ms between two columns: higher = slower
hl.config({ binds = { scroll_event_delay = 0 } })
-- Spring that keeps its momentum from one column to the next (windowsMove = every
-- window move / resize).
hl.curve("slideSpring", { type = "spring", mass = 1, stiffness = 300, damping = 34.64 })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3, spring = "slideSpring" })
local columnWheelLocked = false
local notches, notchDirection, notchId = 0, nil, 0
local function wheel_column(direction)
    return function()
        if columnWheelLocked or not is_scrolling() then return end
        -- count again from zero after a change of direction or a pause
        if direction ~= notchDirection then notches, notchDirection = 0, direction end
        notches = notches + 1
        notchId = notchId + 1
        if notches < columnNotches then
            local id = notchId
            hl.timer(function() if id == notchId then notches = 0 end end, { timeout = 500, type = "oneshot" })
            return
        end
        notches = 0
        columnWheelLocked = true
        hl.timer(function() columnWheelLocked = false end, { timeout = columnDelay, type = "oneshot" })
        hl.dispatch(hl.dsp.layout("focus " .. direction))
    end
end
hl.bind(mainMod .. " + mouse_left", wheel_column("l"), { description = "Previous column (scrolling)" })
hl.bind(mainMod .. " + mouse_right", wheel_column("r"), { description = "Next column (scrolling)" })

-- @config Shortcuts: Wheel between workspaces
-- SUPER + vertical wheel, with its own 300 ms limit, since scroll_event_delay is now 0
local wsWheelLocked = false
local function wheel_workspace(target)
    return function()
        if wsWheelLocked then return end
        wsWheelLocked = true
        hl.timer(function() wsWheelLocked = false end, { timeout = 300, type = "oneshot" })
        hl.dispatch(hl.dsp.focus({ workspace = target }))
    end
end
hl.bind(mainMod .. " + mouse_down", wheel_workspace("e+1"), { description = "Switch to next workspace" })
hl.bind(mainMod .. " + mouse_up",   wheel_workspace("e-1"), { description = "Switch to previous workspace" })
