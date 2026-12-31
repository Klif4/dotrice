-- Volume, microphone and media keys.

-- @config Input: Volume keys and step
-- Volume: tuned for the keyboard's wheel
-- 2% steps instead of 5%, no repeating (one notch = one step), and flock
-- serializes the wpctl calls: otherwise several quick notches read/write in parallel
-- and the volume jumps or goes backwards.
local volLock = "flock $XDG_RUNTIME_DIR/hypr-volume.lock "
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(volLock .. "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 2%+"), { locked = true, description = "Raise volume" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(volLock .. "wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%-"),      { locked = true, description = "Lower volume" })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),                 { locked = true, description = "Mute audio" })

-- @config Input: Microphone key
-- No repeating: holding the key would switch the microphone on and off
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true, description = "Mute microphone" })

-- @config Input: Media keys
for _, k in ipairs({
    { "XF86AudioNext",  "next",       "Next track" },
    { "XF86AudioPrev",  "previous",   "Previous track" },
    { "XF86AudioPlay",  "play-pause", "Play audio" },
    { "XF86AudioPause", "play-pause", "Pause audio" },
}) do
    hl.bind(k[1], hl.dsp.exec_cmd("playerctl " .. k[2]), { locked = true, description = k[3] })
end
