-- Gaps, corners, borders, shadows.

-- Window gaps (overrides conf/windows/default.lua: 10 / 20)
hl.config({
    general = {
        gaps_in  = 6,
        gaps_out = 12,
    }
})

-- Square corners (overrides conf/decorations/default.lua: rounding 10)
 hl.config({
    decoration = {
        rounding = 0,
    }
})

-- Active window easier to spot, without overdoing it
-- (overrides conf/windows/transparent.lua: 1 px white→dark border, which
-- blended into the inactive border on the lower half).
-- The colors come from colors.lua (matugen): they follow the wallpaper.
local function with_alpha(c, a) return (c:gsub("%x%x%)$", a .. ")")) end

hl.config({
    general = {
        border_size = 3,
        col = {
            -- light gradient all the way around: the frame stays readable everywhere
            active_border   = { colors = { primary, tertiary }, angle = 45 },
            -- inactive border almost invisible
            inactive_border = with_alpha(outline_variant, "55"),
        },
    },
    decoration = {
        -- inactive windows fade slightly
        dim_inactive = true,
        dim_strength = 0.12,
        -- only the active window has a shadow: it "floats" above the others
        shadow = {
            color          = "rgba(00000070)",
            color_inactive = "rgba(00000000)",
        },
    },
})
