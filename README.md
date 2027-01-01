# hypr-custom-rice

My Hyprland desktop, organised by domain.

- `settings/`: the settings, 8 short files with a comment for each value. Start here to change something
- `hyprland.lua`: entry point, loads every domain
- `hyprland/<domain>/`: how the desktop behaves (shortcuts, rules, scripts)
- `kitty/`: the terminal
- `gtk/`: colors, icons and font of the GTK apps (Nautilus...)
- `qt/`: look of the Qt apps (VLC...), written by the `qt6ct` program
- `panels/`: the Quickshell panels, one folder per panel (`.qml`, commands, `.lua` for its shortcut)
- `panels/shared/`: look and window shared by all the panels
- `panels/config/`: the settings menu (`SUPER + H`, "Hypr Settings" in the launcher): opens a file of `settings/` in nvim
- `install.sh`: creates the links

Not in the repo: my wallpapers (`~/Pictures/Wallpapers`), except the first one (`wallpapers/`), and the choices made in the wallpaper panel
with the pictures of the lock screen (`~/.local/state/hypr-custom-rice/wallpaper`).

## Settings

`settings/apply.py` checks the files of `settings/`, then gives the values to every program: Hyprland, the panels,
kitty, the lock screen... The panels run it as soon as a file is saved. A wrong value: a notification says which one, nothing changes.
It writes in `~/.local/state/hypr-custom-rice/settings`: never edit these files.

`kitty.conf`, `gtk.css`, `hyprlock.conf`, `hypridle.conf` and `hyprsunset.conf` are templates: `{{name}}` is replaced
by the setting. After a change in one of them, run `settings/apply.py` too.

To add a setting: its line in a `.conf`, its line in `RULES` (`apply.py`), then use it: `settings.name` in Lua,
`Style.settings.name` in the panels, `{{name}}` in a template.

To add a panel: its folder, then one line in `panels/shell.qml` and one in `panels/hyprland.lua`.

## Install

On a new Fedora:

```bash
sudo dnf install git
git clone https://github.com/Klif4/hypr-custom-rice.git ~/.config/hypr-custom-rice
~/.config/hypr-custom-rice/install.sh
```

It installs the programs (from Fedora and two COPR repositories), the fonts and the icons, puts a first
wallpaper in `~/Pictures/Wallpapers`, then makes the links to this repo. It can be run again; `install.sh links` only makes the links.

Then log out and choose "Hyprland (uwsm-managed)" on the login screen. `SUPER + W` changes the wallpaper:
put your images in `~/Pictures/Wallpapers`.

The repo has to be in `~/.config/hypr-custom-rice`: the scripts use this path.

To adapt to the computer: the laptop screen in `hyprland/screens/screens.lua`, the keyboard layout in
`hyprland/input/input.lua`. The keyboard lights are for a Logitech G915 with Solaar, the notes and vaults for
Obsidian in `~/Work/Obsidian`, the usage panel for Claude Code: none of them is installed here.

## Credits

Wallpaper `wallpapers/samurai-mask.jpg`: "Weathered samurai mask with red and black design", from Vecteezy (no. 52273773).
