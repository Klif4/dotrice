-- Sound OSD (AudioOsd.qml): no shortcut, it follows the state of the sound and the microphone.
-- It animates itself: no Hyprland animation
hl.layer_rule({ match = { namespace = "audio-osd" }, no_anim = true })
