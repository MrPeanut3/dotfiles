-- Infinite canvas: hypr-canvas (https://github.com/racconrad/hypr-canvas, source in ~/src/hypr-canvas).
-- The daemon pans floating windows over Hyprland's IPC; the optional plugin adds real zoom.
--
-- Keys
--   SUPER + scroll / = / -        zoom in / out, only while Super is held: letting go snaps back to sharp 1x
--                                 (the plugin sends `hypr-canvas release`; what is under the cursor stays put)
--   SUPER + CTRL + 0              zoom back to 1x
--   SUPER + mouse front/rear side focused window 1.2x bigger / smaller, with a pop; growing stops at the
--                                 visible desktop less a gap, each side on its own
--   SUPER + middle-drag           pan the canvas         SUPER + ALT + scroll/arrows pan in steps
--   SUPER + H                     home (back to origin)  SUPER + BackSpace    previous camera position
--   SUPER + arrows                jump to nearest window SUPER + SHIFT + arrows move focused window
--   SUPER + SHIFT + C             center focused window
--   SUPER + F / SUPER + ALT + F   window big with a gap / real fullscreen; either key puts it back
--                                 (an app's own fullscreen stays inside its window: hyprland.lua)

local bin = os.getenv("HOME") .. "/.local/bin/hypr-canvas"
local mod = "SUPER"
local function canvas(args) return hl.dsp.exec_cmd(bin .. " " .. args) end

-- Each monitor has its own desktop: pan, zoom and jumps act on the monitor under the mouse, and a window
-- changes monitor only by being dragged across.
-- Patched for two monitors: branch multi-monitor in ~/src/hypr-canvas (patch in ../hypr-canvas/).
-- After a Hyprland update: log out/in, then rebuild with  cd ~/src/hypr-canvas && make install install-plugin
-- (To swap the plugin without logging out, load the new .so under a new file name: the same path reuses the old copy.)
hl.on("hyprland.start", function()
    hl.exec_cmd(bin .. " daemon")
    hl.exec_cmd("hyprctl plugin load " .. os.getenv("HOME") .. "/.local/lib/hypr-canvas/hypr-canvas.so")
end)

-- The move animation is off: the daemon turns it on with its glide curve for each pan (jumps, steps, Alt+Tab,
-- home, follow; a short one while dragging the desktop) and off again, so dragging a window stays direct.
hl.animation({ leaf = "windowsMove", enabled = false })

-- The canvas only moves floating windows, so every window floats.
hl.window_rule({
    name  = "float-all-for-canvas",
    match = { class = ".*" },
    float = true,
})

hl.bind(mod .. " + H",           canvas("home"))
-- Super+F: the window grows over the others, a gap around it. Super+Alt+F: real fullscreen.
-- Either key puts it back (the daemon animates both ways).
hl.bind(mod .. " + F",           canvas("fullscreen near"))
hl.bind(mod .. " + ALT + F",     canvas("fullscreen full"))
hl.bind(mod .. " + BackSpace",   canvas("back"))
hl.bind(mod .. " + SHIFT + C",   canvas("center"))

for _, dir in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mod .. " + " .. dir,         canvas("look " .. dir))
    hl.bind(mod .. " + ALT + " .. dir,   canvas("pan " .. dir),  { repeating = true })
    hl.bind(mod .. " + SHIFT + " .. dir, canvas("move " .. dir), { repeating = true })
end

-- Zoom (needs the plugin; without it these only print "plugin canvas not loaded").
hl.bind(mod .. " + mouse_up",   canvas("zoom in"))
hl.bind(mod .. " + mouse_down", canvas("zoom out"))
hl.bind(mod .. " + equal",      canvas("zoom in"))
hl.bind(mod .. " + minus",      canvas("zoom out"))
hl.bind(mod .. " + CTRL + 0",   canvas("zoom reset"))

-- Side buttons (Dark Project Nexus: 276 = front, 275 = rear). Without Super they stay back/forward in apps.
hl.bind(mod .. " + mouse:276",  canvas("grow"))
hl.bind(mod .. " + mouse:275",  canvas("shrink"))

-- Mouse: drag the empty desktop. (Window dragging stays Hyprland's own SUPER + left button bind.)
-- Edge-push ("drag-start edge" on SUPER + mouse:272) is off: with two side-by-side monitors it
-- slid the canvas at the shared edge instead of letting a window cross to the other monitor.
-- The clicks are CONSUMED: with non_consuming the middle click also reached the window under the cursor and pasted into it (primary selection).
hl.bind(mod .. " + mouse:274", canvas("drag-start pan"))
hl.bind(mod .. " + mouse:274", canvas("drag-end"),        { release = true })

for _, ev in ipairs({ { "mouse_up", "up" }, { "mouse_down", "down" }, { "mouse_left", "left" }, { "mouse_right", "right" } }) do
    hl.bind(mod .. " + ALT + " .. ev[1], canvas("pan " .. ev[2] .. " 80"))
end
