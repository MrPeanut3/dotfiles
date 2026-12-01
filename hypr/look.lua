-- The look: square windows with a soft shadow, a 2 px border that fades to off-white (fg) when focused,
-- unfocused windows see-through (focused ones solid, the change fades), and the shell's see-through panels,
-- everything blurred behind. Colours come from the wallpaper (bin/palette.py).
-- Loaded by hyprland.lua (use("look")) and by test/headless.lua.
local c = { bg = "141313", fg = "e5e2e1", muted = "8e9192", accent = "c8c6c6", outline = "e5e2e1", shadow = "000000" }
local ok, gen = pcall(dofile, os.getenv("HOME") .. "/.local/state/hyprland-config/colours.lua")
if ok and type(gen) == "table" then c = gen end

hl.config({
    general = {
        border_size = 2,
        col = {
            active_border = "rgb(" .. (c.outline or c.fg) .. ")",   -- blocky outline, tinted by the wallpaper (was plain off-white)
            inactive_border = "rgba(" .. c.muted .. "44)",   -- bin/hc-wallpaper sets the same two live
        },
    },
    decoration = {
        rounding = 0,                  -- square (was 12, a squircle)
        active_opacity = 1.0,
        inactive_opacity = 0.84,       -- unfocused windows let the wallpaper through (blurred); fades on focus
        fullscreen_opacity = 1.0,
        shadow = {
            enabled = true,
            range = 28,
            render_power = 3,
            offset = "0 6",
            color = "rgba(" .. (c.shadow or "000000") .. "70)",
            color_inactive = "rgba(" .. (c.shadow or "000000") .. "40)",
        },
        blur = {
            enabled = true,            -- behind see-through things: unfocused windows and the shell's panels
            size = 8,
            passes = 3,
            vibrancy = 0.22,
            noise = 0.012,
            popups = true,
        },
    },
    misc = { background_color = "rgb(" .. c.bg .. ")" },
})

-- blur behind every shell surface except the wallpaper; fully clear pixels (the bar's margin) stay clear
hl.layer_rule({ name = "hc-blur", match = { namespace = "^hc-(bar|menu|power|launcher|notifications|overview|keys|wallpaper-picker|polkit)$" }, blur = true, ignore_alpha = 0.05 })
