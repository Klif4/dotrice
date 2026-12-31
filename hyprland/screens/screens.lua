-- Screens: external screens, workspaces per screen, laptop lid, brightness.

-- @config Screens: Laptop screen
local laptop = { output = "eDP-1", mode = "1920x1200@59.95", position = "0x0", scale = 1, vrr = 0, disabled = false }
hl.monitor(laptop)

-- EXTERNAL SCREENS (HP dock) -----------------------------------------------
-- Port names change at every connection (DP-8, DP-9, DP-12...) and the two
-- Huawei screens are identical, with no serial number: no name is relied on.
-- @config Screens: Position and scale
-- Each external screen is placed automatically to the right of the previous one.
hl.monitor({ output = "", mode = "preferred", position = "auto-right", scale = 1 })

-- @config Screens: Workspaces per screen
-- Workspaces by POSITION: 1-4 on the left, 5-8 on the right.
-- (hyprmoncfgd disabled: old profile saved in ~/.config/hyprmoncfg/)
local function place_workspaces()
    local ext = {}
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= "eDP-1" and m.enabled then table.insert(ext, m) end
    end
    if #ext == 0 then return end
    table.sort(ext, function(a, b) return a.position.x < b.position.x end)
    local left, right = ext[1], ext[#ext]
    for i = 1, 8 do
        local target = (i <= 4) and left or right
        pcall(function()
            hl.workspace_rule({ workspace = tostring(i), monitor = target.name, default = (i == 1 or i == 5) })
            hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(i), monitor = target.name }))
        end)
    end
    hl.exec_cmd("logger -t hypr-ws 'gauche=" .. left.name .. " droite=" .. right.name .. "'")
end
hl.on("monitor.added", place_workspaces)
hl.on("monitor.layout_changed", place_workspaces)
place_workspaces()

-- ==========================================================================
-- SCREENS: LAPTOP LID
-- ==========================================================================

-- @config Screens: Laptop lid
-- Lid closed: turn eDP-1 off only if an external screen is connected
-- (without one, logind suspends by itself: HandleLidSwitch=suspend)
-- NB: hyprctl keyword does not work with the Lua config, hence the direct hl.* calls.
hl.bind("switch:on:Lid Switch", function()
    hl.exec_cmd("logger -t hypr-lid closed")
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= "eDP-1" then
            hl.monitor({ output = "eDP-1", disabled = true })
            return
        end
    end
end, { locked = true, description = "Lid closed: disable laptop screen" })

-- Lid opened: turn eDP-1 back on
-- (disabled = false in its settings is required: otherwise the previous disabled = true
-- still applies)
hl.bind("switch:off:Lid Switch", function()
    hl.exec_cmd("logger -t hypr-lid opened")
    hl.monitor(laptop)
end, { locked = true, description = "Lid opened: enable laptop screen" })

-- Lid closed at startup (powered on with the dock's button): the switch:on
-- event comes only once, too early, then the dock reconfigures the screens and
-- eDP-1 comes back on. So the real state of the lid is read again at
-- every screen change and when the config is loaded.
local function apply_lid()
    local f = io.open("/proc/acpi/button/lid/LID0/state")
    if not f then return end
    local closed = f:read("*a"):find("closed")
    f:close()
    if not closed then return end
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= "eDP-1" then
            hl.monitor({ output = "eDP-1", disabled = true })
            return
        end
    end
end
hl.on("monitor.added", apply_lid)
hl.on("monitor.layout_changed", apply_lid)
apply_lid()

-- @config Screens: Brightness keys
-- -e4: finer steps when dark, -n2: never fully off
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true, description = "Increase brightness" })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true, description = "Decrease brightness" })
