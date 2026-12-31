-- Environment variables, given to every app. After a change: log out and back in.

-- @config System: Environment variables
-- Wayland for every kind of app
hl.env("OZONE_PLATFORM", "wayland")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "wayland")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")

-- The session (screen sharing relies on it)
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("DESKTOP_SESSION", "Hyprland")

-- Qt apps: look from qt6ct (../../qt/), no title bar
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")

-- Mouse pointer. Same in ../../gtk/settings-3.ini and settings-4.ini
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-- Scale of the apps
hl.env("GDK_SCALE", "1")
hl.config({ xwayland = { force_zero_scaling = true } })

-- Quickshell: no pop-up when the panels reload, and the icon theme of the GTK apps
hl.env("QS_NO_RELOAD_POPUP", "1")
local settings = io.open(os.getenv("HOME") .. "/.config/hypr-custom/gtk/settings-3.ini")
if settings then
    local theme = settings:read("*a"):match("gtk%-icon%-theme%-name%s*=%s*([^\n]+)")
    settings:close()
    if theme then hl.env("QS_ICON_THEME", theme) end
end

-- Personal programs. Only once: this file runs again at every reload.
local path = os.getenv("PATH") or ""
for _, folder in ipairs({ "/.local/bin", "/.cargo/bin" }) do
    folder = os.getenv("HOME") .. folder
    if not (":" .. path .. ":"):find(":" .. folder .. ":", 1, true) then path = folder .. ":" .. path end
end
hl.env("PATH", path)
