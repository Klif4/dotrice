-- Notifications (Notifications.qml), replacing SwayNC. No shortcut; to open them:
--   quickshell -p ~/.config/panels ipc call notifications toggle
-- ML4W still starts SwayNC at login: notif.sh stops it right away, and
-- ~/.local/bin/swaync-client replaces its command (otherwise it blocks ML4W).
-- If the panels are not running, SwayNC comes back by itself at the next notification.

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "notifications-panel" }, no_anim = true })
hl.layer_rule({ match = { namespace = "notification-popups" }, no_anim = true })
