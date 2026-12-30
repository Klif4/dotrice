-- Gaps, corners, borders, shadows.
-- The numbers come from the Settings app (settings/), which runs this file again
-- at every change. Default values: settings/defaults.json

-- dofile, not require: the values must be read again each time
local settings = dofile(os.getenv("HOME") .. "/.config/hypr-custom/hyprland/settings.lua")

-- Active window easier to spot, without overdoing it
-- (overrides conf/windows/transparent.lua: 1 px white→dark border, which
-- blended into the inactive border on the lower half).
-- The colors come from colors.lua (matugen): they follow the wallpaper.
local function with_alpha(c, a) return (c:gsub("%x%x%)$", a .. ")")) end

hl.config({
    general = {
        gaps_in     = settings.gapsIn,
        gaps_out    = settings.gapsOut,
        border_size = settings.borderSize,
        col = {
            -- light gradient all the way around: the frame stays readable everywhere
            active_border   = { colors = { primary, tertiary }, angle = 45 },
            -- inactive border almost invisible
            inactive_border = with_alpha(outline_variant, "55"),
        },
    },
    decoration = {
        rounding = settings.rounding,
        -- inactive windows fade slightly
        dim_inactive = settings.dimInactive,
        dim_strength = settings.dimStrength,
        -- only the active window has a shadow: it "floats" above the others
        shadow = {
            enabled        = settings.shadow,
            range          = settings.shadowRange,
            color          = "rgba(00000070)",
            color_inactive = "rgba(00000000)",
        },
    },
})
