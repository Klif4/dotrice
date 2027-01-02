#!/usr/bin/python3
"""Checks the settings (*.conf of this folder), then gives them to every program.

  apply.py          after a change: writes the files below, reloads what has changed
  apply.py --write  only writes the files

Written in ~/.local/state/hypr-custom-rice/settings, never edited by hand:
  settings.lua      read by Hyprland (../hyprland.lua)
  settings.json     read by the panels (../panels/shared/Style.qml) and the scripts
  the TEMPLATES     the config of other programs, with the values instead of {{name}}

If a setting is wrong, nothing is written: everything stays as it was.
To add a setting: its line in a .conf, its line in RULES, then use it.
"""
import json
import re
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
OUT = Path.home() / ".local/state/hypr-custom-rice/settings"

TEMPLATES = [
    "kitty/kitty.conf",
    "gtk/gtk.css",
    "hyprland/session/hyprlock.conf",
    "hyprland/session/hypridle.conf",
    "panels/control-center/hyprsunset.conf",
]


# ---------------------------------------------------- What is accepted

def number(low, high, whole=True):
    def read(text):
        try:
            value = int(text) if whole else float(text)
        except ValueError:
            raise ValueError("a whole number" if whole else "a number (with a dot: 1.5)")
        if not low <= value <= high:
            raise ValueError(f"between {low} and {high}")
        return value
    return read


def numbers(low, high, count=None):
    def read(text):
        values = [number(low, high)(part.strip()) for part in text.split(",")]
        if count and len(values) != count:
            raise ValueError(f"{count} numbers separated by commas")
        return values
    return read


def choice(**values):
    def read(text):
        if text not in values:
            raise ValueError(" or ".join(values))
        return values[text]
    return read


def color(text):
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", text):
        raise ValueError('a color like "#c0c6d5"')
    return text.lower()


def words(text):
    if not text:
        raise ValueError("some text")
    return text


def drawer(text):
    parts = [part.strip() for part in text.split(",", 2)]
    if len(parts) != 3 or not all(parts) or not re.fullmatch(r"\w+", parts[0]):
        raise ValueError("key, class, command")
    return dict(zip(("key", "class", "command"), parts))


yes_no = choice(yes=True, no=False)
percent = number(0, 100)
minutes = number(0, 1440)

RULES = {
    "windows": {
        "gap_between": number(0, 200), "gap_edges": number(0, 200),
        "border_size": number(0, 50), "corner_radius": number(0, 100),
        "window_width": number(10, 100), "width_steps": numbers(10, 100),
        "center_window": yes_no,
        "inactive_opacity": number(10, 100), "inactive_darkness": percent,
        "blur": yes_no, "blur_strength": number(1, 10), "xray": yes_no,
        "shadow": yes_no, "shadow_size": number(0, 200),
    },
    "colors": {"accent": color, "background": color, "text": color, "error": color},
    "animations": {
        "animations": yes_no, "animation_speed": number(0.1, 10, whole=False),
        # The names of Hyprland. "popin 100%" keeps its size: only the fade is left
        "window_animation": choice(grow="popin 60%", slide="slide", fade="popin 100%"),
        "workspace_animation": choice(horizontal="slide", vertical="slidevert", fade="fade"),
    },
    "mouse": {
        "pointer_speed": number(-1, 1, whole=False), "focus": choice(click="click", hover="hover"),
        "natural_scroll": yes_no, "wheel_notches": number(1, 20), "workspace_pause": number(0, 5000),
    },
    "power": {
        "dim_after": minutes, "lock_after": minutes, "screen_off_after": minutes, "suspend_after": minutes,
        "battery_low": percent, "battery_critical": percent,
        "night_warmth": number(1000, 10000), "night_brightness": number(10, 100),
    },
    "terminal": {
        "terminal_font": words, "terminal_font_size": number(4, 72, whole=False),
        "terminal_opacity": percent, "terminal_margin": number(0, 200), "terminal_history": number(0, 1000000),
    },
    "panels": {
        "panel_font": words, "panel_darkness": percent, "panel_xray": yes_no, "panel_opening": number(0, 5000),
        "launcher_size": number(0.5, 3, whole=False), "launcher_columns": number(1, 12),
        "notification_seconds": numbers(1, 3600, count=3), "notification_max": number(1, 20),
        "pomodoro_rounds": number(1, 12),
    },
    "apps": {"terminal": words, "browser": words, "file_manager": words},
}

# Files where you choose the names: one value for the whole file, {name: ...}
LISTS = {"special-workspaces": ("special_workspaces", drawer)}
RESERVED = {"sharing-bar"}  # used by special-workspaces.lua


# ---------------------------------------------------------------- Read

def read_settings():
    values, problems = {}, []
    for name, rules in [*RULES.items(), *LISTS.items()]:
        free = name in LISTS
        if free:
            list_name, read = rules
            rules = {}
            values[list_name] = {}
        file = f"{name}.conf"
        seen = set()
        for place, line in enumerate((HERE / file).read_text().splitlines(), 1):
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            key, equal, text = (part.strip() for part in line.partition("="))
            if not equal:
                problems.append(f"{file}, line {place}: write it like this: name = value")
            elif free:
                try:
                    if not re.fullmatch(r"[a-z0-9-]+", key) or key in RESERVED or key in values[list_name]:
                        raise ValueError("another name (lowercase letters, numbers, dashes, used once)")
                    value = read(text)
                    if any(value["key"].lower() == other["key"].lower() for other in values[list_name].values()):
                        raise ValueError("a key that is not already in this file")
                    values[list_name][key] = value
                except ValueError as expected:
                    problems.append(f'{file}, line {place}: {key} = "{text}", expected: {expected}')
            elif key not in rules:
                problems.append(f'{file}, line {place}: "{key}" is not a setting')
            else:
                seen.add(key)
                text = text.strip("\"'")
                try:
                    values[key] = rules[key](text)
                except ValueError as expected:
                    problems.append(f'{file}, line {place}: {key} = "{text}", expected: {expected}')
        problems += [f'{file}: the line "{key} = ..." is missing' for key in rules if key not in seen]
    return values, problems


# --------------------------------------------------------------- Write

def is_light(color):
    red, green, blue = (int(color[i:i + 2], 16) for i in (1, 3, 5))
    return 0.299 * red + 0.587 * green + 0.114 * blue > 128


def for_templates(values):
    """The settings, in the units of the other programs."""
    light = is_light(values["accent"])
    result = {
        **values,
        "accent_hex": values["accent"][1:], "error_hex": values["error"][1:],
        "on_accent_hex": values["on_accent"][1:],
        "gtk_on_accent": "#151c27" if light else "#ffffff",
        "terminal_opacity": values["terminal_opacity"] / 100,
        "night_brightness": values["night_brightness"] / 100,
    }
    for step in ("dim_after", "lock_after", "screen_off_after", "suspend_after"):
        result[step] = values[step] * 60 or 2000000  # never: 23 days
    return result


def lua(value):
    if isinstance(value, list):
        return "{ " + ", ".join(map(lua, value)) + " }"
    if isinstance(value, dict):
        return "{ " + ", ".join(f"[{lua(k)}] = {lua(v)}" for k, v in value.items()) + " }"
    return json.dumps(value, ensure_ascii=False)


def outputs(values):
    values = {**values, "on_accent": "#2a313c" if is_light(values["accent"]) else "#ffffff"}
    files = {
        "settings.json": json.dumps(values, indent=2, ensure_ascii=False) + "\n",
        "settings.lua": "return {\n" + "".join(f"    {k} = {lua(v)},\n" for k, v in values.items()) + "}\n",
    }
    replace = for_templates(values)
    for path in TEMPLATES:
        text = (ROOT / path).read_text()
        files[Path(path).name] = re.sub(r"\{\{(\w+)\}\}", lambda found: str(replace[found[1]]), text)
    return files


def write(files):
    """Returns the names of the files that were there and have changed."""
    OUT.mkdir(parents=True, exist_ok=True)
    changed = set()
    for name, text in files.items():
        file = OUT / name
        old = file.read_text() if file.exists() else None
        if old != text:
            file.write_text(text)
            if old is not None:
                changed.add(name)
    return changed


# -------------------------------------------------------------- Reload

def run(*command):
    return subprocess.run(command, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0


def restart(program):
    """Only if it is running: the night light may be off."""
    if not run("pkill", "-x", program):
        return
    for _ in range(40):
        if not run("pgrep", "-x", program):
            break
        time.sleep(0.05)
    subprocess.Popen([program], start_new_session=True, stdin=subprocess.DEVNULL,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def reload(changed):
    # The panels read settings.json again by themselves. hyprlock reads its file when it starts.
    if "settings.lua" in changed:
        run("hyprctl", "reload")
    if "kitty.conf" in changed:
        run("pkill", "-USR1", "-x", "kitty")
    if "hypridle.conf" in changed:
        restart("hypridle")
    if "hyprsunset.conf" in changed:
        restart("hyprsunset")


def main():
    values, problems = read_settings()
    if problems:
        print("\n".join(problems), file=sys.stderr)
        sys.exit(1)
    changed = write(outputs(values))
    if "--write" not in sys.argv:
        reload(changed)


main()
