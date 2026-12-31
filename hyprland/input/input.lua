-- Keyboard and mouse.

-- @config Input: Num Lock and mouse focus
-- Num Lock on at session start
-- follow_mouse = 2 (overrides input.lua: 1): hovering no longer changes the
-- active window, a click is needed. Scrolling still goes to the hovered window.
hl.config({
    input = {
        numlock_by_default = true,
        follow_mouse = 2,
    }
})
