-- Notifications (Notifications.qml). No shortcut; to open them:
--   quickshell -p ~/.config/hypr-custom-rice/panels ipc call notifications toggle

-- The panel animates itself: no Hyprland animation (name = "layerName" or namespace in the .qml)
hl.layer_rule({ match = { namespace = "notifications-panel" }, no_anim = true })
hl.layer_rule({ match = { namespace = "notification-popups" }, no_anim = true })
