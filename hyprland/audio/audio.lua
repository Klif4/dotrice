-- Volume keys.

-- @config Input: Volume keys and step
-- Volume: tuned for the keyboard's wheel (overrides conf/keybindings/default.lua)
-- 2% steps instead of 5%, no repeating (one notch = one step), and flock
-- serializes the wpctl calls: otherwise several quick notches read/write in parallel
-- and the volume jumps or goes backwards.
local volLock = "flock $XDG_RUNTIME_DIR/hypr-volume.lock "
hl.unbind("XF86AudioRaiseVolume")
hl.unbind("XF86AudioLowerVolume")
hl.unbind("XF86AudioMute")
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(volLock .. "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 2%+"), { locked = true, description = "Raise volume" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(volLock .. "wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%-"),      { locked = true, description = "Lower volume" })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),                 { locked = true, description = "Mute audio" })
