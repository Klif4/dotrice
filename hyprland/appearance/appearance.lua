-- Gaps, corners, borders, shadows, blur, opacity.
-- Most values come from settings/windows.conf and settings/colors.conf.

-- Active window easier to spot, without overdoing it

hl.config({
    general = {
        gaps_in     = settings.gap_between,
        gaps_out    = settings.gap_edges,
        border_size = settings.border_size,
        col = {
            active_border   = "rgba(" .. settings.accent:sub(2) .. "ff)",
            -- inactive border almost invisible
            inactive_border = "rgba(47464855)",
        },
    },
    decoration = {
        rounding = settings.corner_radius,
        active_opacity     = 1.0,
        inactive_opacity   = settings.inactive_opacity / 100,
        fullscreen_opacity = 1.0,
        -- inactive windows fade slightly
        dim_inactive = true,
        dim_strength = settings.inactive_darkness / 100,
        -- only the active window has a shadow: it "floats" above the others
        shadow = {
            enabled        = settings.shadow,
            range          = settings.shadow_size,
            render_power   = 2,
            color          = "rgba(00000070)",
            color_inactive = "rgba(00000000)",
        },
        -- blur behind see-through windows. xray: shows the wallpaper, not the windows in between
        blur = {
            enabled           = settings.blur,
            size              = settings.blur_strength,
            passes            = 4,
            new_optimizations = true,
            ignore_opacity    = true,
            xray              = settings.xray,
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
