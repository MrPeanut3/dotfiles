-- hyprland-config: Lukas's Hyprland, soft and endless.
-- Installed by ../install.sh as ~/.config/hypr/hyprland.lua, and this folder as ~/.config/hypr/hc (symlinks into the repo).
-- No workspaces: every window floats, and hypr-canvas pans the view (canvas.lua).
-- The shell (bar, launcher, panels, lock) is Quickshell: ../quickshell, run as `qs -c hyprland-config`.

local home = os.getenv("HOME")
local qs = "qs -c hyprland-config ipc call shell "
local terminal = "kitty"
local fileManager = "nautilus --new-window"   -- the xdg default for folders (Thunar until 2026-11-30)
local browser = "firefox"

---------------- monitors ----------------
-- Any monitor works as it is. A machine's own arrangement goes in local.lua (end of this file).
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

---------------- autostart ----------------
hl.on("hyprland.start", function()
    hl.exec_cmd(home .. "/.local/bin/hc-shell")   -- runs qs -c hyprland-config, logs why it ever exits and starts it again
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
end)

---------------- colours (from the wallpaper, via bin/palette.py) ----------------
local c = { bg = "141313", fg = "e5e2e1", muted = "8e9192", accent = "c8c6c6" }
local ok, gen = pcall(dofile, home .. "/.local/state/hyprland-config/colours.lua")
if ok and type(gen) == "table" then c = gen end

---------------- general (the look: rounding, shadow, blur, border colours is in look.lua) ----------------
hl.config({
    general = {
        gaps_in = 0,
        gaps_out = 0,
        resize_on_border = false,  -- the hypr-canvas plugin resizes from the four corners only
        allow_tearing = false,
        layout = "dwindle",
    },
    animations = { enabled = true },
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo = true,
        background_color = "rgb(" .. c.bg .. ")",
        -- if the shell ever dies while locked, restarting it (qs -c hyprland-config) can unlock again
        allow_session_lock_restore = true,
    },
    layers = {
        allow_new_top_layers_over_existing_fullscreen = true,
    },
    -- focusing a window (Alt+Tab, Super+arrows, the launcher's Windows mode) leaves the cursor where it is
    cursor = { no_warps = true },
    input = {
        kb_layout = "us",
        follow_mouse = 1,
        -- focus follows the mouse only when it crosses into another window, not on every twitch inside one:
        -- after Alt+Tab (which leaves the cursor where it is) a small move doesn't take focus back
        mouse_refocus = false,
        sensitivity = 0,
        touchpad = { natural_scroll = false },
    },
})

-- The other parts live next to this file in the repo. Hyprland may load this file through its symlink
-- (parts found as hc.<name>, ~/.config/hypr/hc is linked to this folder) or resolved into the repo
-- (parts found as <name>), so both are tried. A broken part shows a notification instead of taking every
-- bind down (emergency mode); with HC_VERIFY=1 (install.sh's check) it fails the check instead.
local function broken(what, err)
    if os.getenv("HC_VERIFY") == "1" then error(what .. ": " .. tostring(err)) end
    local msg = tostring(err):gsub("'", "")
    hl.exec_cmd("notify-send -u critical -a Hyprland '" .. what .. " failed' '" .. msg .. "'")
end

local function use(name)
    local ok, err = pcall(require, name)
    if not ok then ok, err = pcall(require, "hc." .. name) end
    if not ok then broken("Config part " .. name, err) end
end

-- rounded windows, shadow, blur behind the shell (look.lua); windows and panels pop in and fade (animations.lua)
use("look")
use("animations")

---------------- windows ----------------
hl.window_rule({ name = "suppress-maximize-events", match = { class = ".*" }, suppress_event = "maximize" })
-- An app's own fullscreen (F11, a video's fullscreen button) stays inside its window: the app hides its
-- toolbars and fills the window, but the window keeps its size and place on the canvas.
-- Super+Alt+F is still real fullscreen (hypr-canvas sets both states, patches 0024-0025). While a window is
-- in real fullscreen the rule is off, so the app's own exit (F11, Esc, a video's button) takes it out of it.
hl.window_rule({ name = "fullscreen-in-window", match = { class = ".*", fullscreen = false }, sync_fullscreen = false })
hl.window_rule({
    name = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})
-- Shell popups pop in like windows (animations.lua). The bar and wallpaper are always there, and the
-- screenshot overlay must cover the screen at once, so those three snap.
hl.layer_rule({ name = "hc-no-anim", match = { namespace = "^hc-(bar|wallpaper|screenshot)$" }, no_anim = true })

---------------- keys (sheet: Super+/) ----------------
local mod = "SUPER"

-- windows
hl.bind(mod .. " + C", hl.dsp.window.close())
-- hide the focused window (not closed), again: back where it was (bin/hc-hide)
hl.bind(mod .. " + A", hl.dsp.exec_cmd(home .. "/.local/bin/hc-hide"))
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- apps
hl.bind(mod .. " + Q", hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mod .. " + B", hl.dsp.exec_cmd(browser))

-- shell
hl.bind(mod .. " + SPACE", hl.dsp.exec_cmd(qs .. "launcher apps"))
hl.bind(mod .. " + V", hl.dsp.exec_cmd(qs .. "launcher clip"))
hl.bind(mod .. " + PERIOD", hl.dsp.exec_cmd(qs .. "launcher emoji"))
hl.bind(mod .. " + N", hl.dsp.exec_cmd(qs .. "toggle control"))
hl.bind(mod .. " + W", hl.dsp.exec_cmd(qs .. "toggle wallpaper"))
hl.bind(mod .. " + L", hl.dsp.exec_cmd(qs .. "lock"))
hl.bind("PRINT", hl.dsp.exec_cmd(qs .. "toggle screenshot"))
hl.bind("SHIFT + PRINT", hl.dsp.exec_cmd(qs .. "toggle record"))   -- again: stop
hl.bind(mod .. " + SLASH", hl.dsp.exec_cmd(qs .. "toggle keys"))
hl.bind(mod .. " + TAB", hl.dsp.exec_cmd(qs .. "toggle overview"))
hl.bind(mod .. " + M", hl.dsp.exit())

-- the live fractal wallpaper: Super+Shift+scroll zooms it out (endlessly) / back in, Super+Shift+0 resets (Super+scroll is the desktop's zoom).
-- A notch is a word appended to a file that the shell follows (a few ms); `qs ipc call` per notch was a whole Qt process, 100-250 ms and uneven.
local fz = 'echo %s >> "$XDG_RUNTIME_DIR/hc-fzoom"'
hl.bind(mod .. " + SHIFT + mouse_down", hl.dsp.exec_cmd(string.format(fz, "out")))
hl.bind(mod .. " + SHIFT + mouse_up",   hl.dsp.exec_cmd(string.format(fz, "in")))
hl.bind(mod .. " + SHIFT + 0",          hl.dsp.exec_cmd(string.format(fz, "reset")))

-- media keys
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

-- Alt+Tab: no list, the view glides to the next window and focuses it (hypr-canvas cycle)
use("alttab")

-- the endless desktop: Super+arrows, Super+middle drag, Super+scroll, Super+H
use("canvas")

---------------- this machine ----------------
-- Monitors, keyboard layout, mouse speed: ~/.config/hyprland-config/local.lua. setup.sh writes a starter;
-- it isn't part of the repo. Loaded last, so it can change anything above.
local localFile = home .. "/.config/hyprland-config/local.lua"
local found = io.open(localFile)
if found then
    found:close()
    local ok, err = pcall(dofile, localFile)
    if not ok then broken("local.lua", err) end
end
