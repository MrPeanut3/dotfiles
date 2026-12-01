-- Alt+Tab without a list: the view glides to the next window on this monitor's desktop and focuses it,
-- in reading order (left to right, then top to bottom; wraps). Alt+Shift+Tab goes back. Held Tab repeats.
-- Plain binds, no submap (a submap once trapped every other bind when Alt's release was missed).
-- HC_CANVAS points the test Hyprland (test/headless.sh) at its own daemon.
local canvas = os.getenv("HC_CANVAS") or (os.getenv("HOME") .. "/.local/bin/hypr-canvas")

hl.bind("ALT + TAB", hl.dsp.exec_cmd(canvas .. " cycle next"), { repeating = true })
hl.bind("ALT + SHIFT + TAB", hl.dsp.exec_cmd(canvas .. " cycle prev"), { repeating = true })
