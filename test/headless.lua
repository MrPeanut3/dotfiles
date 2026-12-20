-- Headless Hyprland for testing the shell without touching the real desktop (see headless.sh).
hl.monitor({ output = "WAYLAND-1", disabled = true })
hl.monitor({ output = "HEADLESS-1", mode = "1920x1080@60", position = "0x0", scale = 1 })
hl.monitor({ output = "HEADLESS-2", mode = "1080x1920@60", position = "-1080x0", scale = 1 })
hl.config({
    general = { gaps_in = 0, gaps_out = 0, border_size = 2, resize_on_border = false, col = { active_border = "rgb(c8c6c6)", inactive_border = "rgb(8e9192)" } },
    decoration = { rounding = 0, shadow = { enabled = false }, blur = { enabled = false } },
    animations = { enabled = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, background_color = "rgb(202020)" },
})
hl.window_rule({ name = "float", match = { class = ".*" }, float = true })
hl.window_rule({ name = "nomax", match = { class = ".*" }, suppress_event = "maximize fullscreen" })
-- the real shortcuts, calling the test shell and canvas (HC_QS, HC_CANVAS) with the test's own changes (HC_KEYBINDS): set by headless.sh
local keys = dofile(os.getenv("HC_REPO") .. "/hypr/keybinds.lua")
keys.defaults()
keys.user()
-- the real look and animations
dofile(os.getenv("HC_REPO") .. "/hypr/look.lua")
dofile(os.getenv("HC_REPO") .. "/hypr/animations.lua")
