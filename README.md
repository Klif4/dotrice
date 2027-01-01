# hypr-custom-rice

My Hyprland desktop, organised by domain.

- `hyprland.lua`: entry point, loads every domain
- `hyprland/<domain>/`: how the desktop behaves (shortcuts, rules, scripts)
- `kitty/`: the terminal
- `gtk/`: colors, icons and font of the GTK apps (Nautilus...)
- `qt/`: look of the Qt apps (VLC...), written by the `qt6ct` program
- `panels/`: the Quickshell panels, one folder per panel (`.qml`, commands, `.lua` for its shortcut)
- `panels/shared/`: look and window shared by all the panels
- `panels/config/`: the config menu, "Hypr Settings" in the launcher: opens a setting in nvim, at the right line
- `install.sh`: creates the links

Not in the repo: my wallpapers (`~/Pictures/Wallpapers`), except the first one (`wallpapers/`), and the choices made in the wallpaper panel
with the pictures of the lock screen (`~/.local/state/dotrice/wallpaper`).

The config menu only holds what is tuned by hand, by eye: no shortcuts, rules or scripts.
To add a setting to it: a comment just above its lines, `-- @config Group: Title`
(`//` in QML, `#` in Python, shell, `.conf` and `.ini`, `/* */` in CSS). The groups are ordered in `panels/config/Config.qml`.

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
