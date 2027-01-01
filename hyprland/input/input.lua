-- Keyboard, mouse, touchpad and gestures.

hl.config({
    input = {
        -- Keyboard layout
        kb_layout  = "fr",
        kb_options = "grp:alt_shift_toggle", -- ALT + SHIFT: next layout, if there are several
        numlock_by_default = true,           -- Num Lock on at session start

        -- Mouse and touchpad: settings/mouse.conf
        -- 2: hovering does not change the active window, a click is needed. Scrolling
        -- still goes to the hovered window. (1: hovering is enough)
        follow_mouse = settings.focus == "click" and 2 or 1,
        sensitivity  = settings.pointer_speed,

        -- Touchpad
        touchpad = {
            natural_scroll = settings.natural_scroll,
        },
    },
})

-- 3 fingers up / down: change workspace
hl.gesture({ fingers = 3, direction = "vertical", action = "workspace" })

-- 3 fingers left / right: move through the columns
hl.gesture({ fingers = 3, direction = "horizontal", action = "scroll_move", scale = 0.9 })

-- 4 fingers, spread / pinch: full screen on / off
hl.gesture({ fingers = 4, direction = "pinchout", action = function()
    hl.dispatch(hl.dsp.window.fullscreen({ action = "set" }))
end })
hl.gesture({ fingers = 4, direction = "pinchin", action = function()
    hl.dispatch(hl.dsp.window.fullscreen({ action = "unset" }))
end })
