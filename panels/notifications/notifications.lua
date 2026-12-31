-- Notifications (Notifications.qml), replacing SwayNC. No shortcut; to open them:
--   quickshell -p ~/.config/panels ipc call notifications toggle
-- SwayNC is still installed: a notification sent before the panels are ready starts it.
-- notif.sh then stops it. ~/.local/bin/swaync-client replaces its command, for ML4W.
-- If the panels are not running, SwayNC comes back by itself at the next notification.

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "notifications-panel" }, no_anim = true })
hl.layer_rule({ match = { namespace = "notification-popups" }, no_anim = true })
