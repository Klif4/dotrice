-- Shortcuts that open applications.

-- SUPER + C: Claude Code instead of the calculator.
-- The actual command lives in ~/.local/share/applications/claude-code.desktop
hl.unbind(mainMod .. " + C")
hl.bind(
    mainMod .. " + C",
    hl.dsp.exec_cmd("gtk-launch claude-code.desktop"),
    { description = "Open Claude Code" }
)

-- SUPER + O: Obsidian (flatpak md.obsidian.Obsidian)
hl.bind(
    mainMod .. " + O",
    hl.dsp.exec_cmd("gtk-launch md.obsidian.Obsidian.desktop"),
    { description = "Open Obsidian" }
)

-- SUPER + Y: YouTube (Brave PWA)
-- The actual command lives in ~/.local/share/applications/brave-youtube.desktop
hl.bind(
    mainMod .. " + Y",
    hl.dsp.exec_cmd("gtk-launch brave-youtube.desktop"),
    { description = "Open YouTube" }
)

-- SUPER + RETURN: terminal (same as ML4W, kept here next to the other apps)
hl.unbind(mainMod .. " + RETURN")
hl.bind(
    mainMod .. " + RETURN",
    hl.dsp.exec_cmd("~/.config/ml4w/settings/terminal.sh"),
    { description = "Open the terminal" }
)
