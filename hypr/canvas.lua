-- Infinite canvas: hypr-canvas (https://github.com/racconrad/hypr-canvas, source in ~/src/hypr-canvas).
-- The daemon pans floating windows over Hyprland's IPC; the optional plugin adds real zoom.
--
-- The shortcuts (Super+scroll, Super+arrows, Super+middle drag, ...) are in keybinds.json. Good to know about them:
--   zoom stays when Super is let go; Super+Ctrl+0 or scrolling back ends it (`zoom_hold = true` in hypr-canvas/config: only while
--     Super is held). Without the plugin the zoom keys only print "plugin canvas not loaded"
--   grow and shrink: 1.2x with a pop; growing stops at the visible desktop less a gap, each side on its own. Default: the mouse's side
--     buttons (Dark Project Nexus: 276 = front, 275 = rear); without Super they stay back/forward in apps
--   enlarge / fullscreen: the window big with a gap / real fullscreen; either key puts it back, animated both ways
--     (an app's own fullscreen stays inside its window: hyprland.lua)
--   pan with the mouse: the click is consumed; with non_consuming the middle click also reached the window under the cursor and pasted into it
--   edge-push ("drag-start edge" while dragging a window) is not used: with two side-by-side monitors it slid the canvas at the
--     shared edge instead of letting a window cross to the other monitor
--   Alt+Tab has no list: the view glides to the next window on this monitor's desktop (left to right, then top to bottom; wraps). Plain
--     binds, no submap: a submap once trapped every other bind when Alt's release was missed

local bin = os.getenv("HOME") .. "/.local/bin/hypr-canvas"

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
