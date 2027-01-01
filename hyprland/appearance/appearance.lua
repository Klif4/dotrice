-- Gaps, corners, borders, shadows, blur, opacity.

-- Active window easier to spot, without overdoing it

hl.config({
    general = {
        -- @config Appearance: Gaps, borders and corners
        gaps_in     = 6,
        gaps_out    = 12,
        border_size = 3,
        col = {
            -- light gradient all the way around: the frame stays readable everywhere
            active_border   = { colors = { "rgba(c0c6d5ff)", "rgba(bdc7dcff)" }, angle = 45 },
            -- inactive border almost invisible
            inactive_border = "rgba(47464855)",
        },
    },
    decoration = {
        rounding = 0,
        -- @config Appearance: Inactive windows, opacity and dimming
        active_opacity     = 1.0,
        inactive_opacity   = 0.9,
        fullscreen_opacity = 1.0,
        -- inactive windows fade slightly
        dim_inactive = true,
        dim_strength = 0.12,
        -- @config Appearance: Shadow
        -- only the active window has a shadow: it "floats" above the others
        shadow = {
            enabled        = true,
            range          = 32,
            render_power   = 2,
            color          = "rgba(00000070)",
            color_inactive = "rgba(00000000)",
        },
        -- @config Appearance: Blur behind windows
        -- behind see-through windows. xray: shows the wallpaper, not the windows in between
        blur = {
            enabled           = true,
            size              = 4,
            passes            = 4,
            new_optimizations = true,
            ignore_opacity    = true,
            xray              = true,
            vibrancy          = 0.1696,
        },
    },
})

-- Hyprland's own logo, wallpaper and splash text: off
hl.config({
    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        force_default_wallpaper  = 0,
    },
})
