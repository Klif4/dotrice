-- Animations. Moving windows (windowsMove) is in scrolling.lua.

hl.curve("md3_decel", { type = "bezier", points = { {0.05, 0.7}, {0.1, 1} } })
hl.curve("md3_accel", { type = "bezier", points = { {0.3, 0}, {0.8, 0.15} } })
hl.curve("menu_decel", { type = "bezier", points = { {0.1, 1}, {0, 1} } })
hl.curve("menu_accel", { type = "bezier", points = { {0.38, 0.04}, {1, 0.07} } })

-- On / off, general speed and styles: settings/animations.conf
-- speed = duration, in tenths of a second: higher = slower
local faster = settings.animation_speed
hl.config({ animations = { enabled = settings.animations } })
hl.animation({ leaf = "windows", enabled = true, speed = 3 / faster, bezier = "md3_decel", style = settings.window_animation })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3 / faster, bezier = "md3_decel", style = settings.window_animation })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3 / faster, bezier = "md3_accel", style = settings.window_animation })
hl.animation({ leaf = "border", enabled = true, speed = 10 / faster, bezier = "default" })
hl.animation({ leaf = "fade", enabled = true, speed = 3 / faster, bezier = "md3_decel" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 3 / faster, bezier = "menu_decel", style = "slide" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.6 / faster, bezier = "menu_accel" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 2 / faster, bezier = "menu_decel" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 4.5 / faster, bezier = "menu_accel" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 7 / faster, bezier = "menu_decel", style = settings.workspace_animation })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3 / faster, bezier = "md3_decel", style = "slidevert" })
