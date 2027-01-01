-- Shortcuts that open applications. The terminal, browser and file manager: settings/apps.conf

-- SUPER + C: Claude Code.
-- The actual command lives in ~/.local/share/applications/claude-code.desktop
hl.bind(
    mainMod .. " + C",
    hl.dsp.exec_cmd("gtk-launch claude-code.desktop"),
    { description = "Open Claude Code" }
)

-- SUPER + Y: YouTube (Brave PWA)
-- The actual command lives in ~/.local/share/applications/brave-youtube.desktop
hl.bind(
    mainMod .. " + Y",
    hl.dsp.exec_cmd("gtk-launch brave-youtube.desktop"),
    { description = "Open YouTube" }
)

-- SUPER + SPACE: terminal
hl.bind(
    mainMod .. " + SPACE",
    hl.dsp.exec_cmd(settings.terminal),
    { description = "Open the terminal" }
)

-- SUPER + B: browser
hl.bind(
    mainMod .. " + B",
    hl.dsp.exec_cmd(settings.browser),
    { description = "Open the browser" }
)

-- SUPER + E: file manager
hl.bind(
    mainMod .. " + E",
    hl.dsp.exec_cmd(settings.file_manager),
    { description = "Open the filemanager" }
)
