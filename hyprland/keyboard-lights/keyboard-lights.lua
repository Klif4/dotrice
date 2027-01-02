-- Logitech G915: while SUPER is held, the shortcut keys take their color and the
-- white keys dim. The colors are at the top of keyboard-lights.py.

local script = os.getenv("HOME") .. "/.config/hypr-custom-rice/hyprland/keyboard-lights/keyboard-lights.py"

-- 1<> never blocks, even if the program is not running
local function send(state)
    return hl.dsp.exec_cmd('p="$XDG_RUNTIME_DIR/keyboard-lights"; [ -p "$p" ] && echo ' .. state .. ' 1<>"$p"')
end

-- non_consuming + transparent: the SUPER + ... shortcuts keep working, and the release
-- is seen even after one of them. locked: also seen when SUPER + CTRL + L locks the screen.
hl.bind("Super_L", send("down"),
    { non_consuming = true, transparent = true, ignore_mods = true, locked = true, description = "Keyboard lights: show the shortcuts" })
hl.bind("Super_L", send("up"),
    { release = true, non_consuming = true, transparent = true, ignore_mods = true, locked = true, description = "Keyboard lights: back to normal" })

hl.on("hyprland.start", function()
    hl.exec_cmd(script)
end)
