-- Animations. Windows and every shell popup (menus, launcher, notifications, power, key sheet, Alt+Tab,
-- overview, wallpaper picker, polkit) pop in like hypr-canvas grow: from a little smaller, fast start, a small
-- overshoot, settling, with a fade (panels from 92 %, so they grow out of the bar softly). They close faster,
-- shrinking slightly as they fade. The focus border, shadow and see-through fade from window to window.
-- Panning glides: hypr-canvas switches windowsMove on with its own "hc-glide" curve for each pan and off after
-- (off here, so dragging a window by hand stays direct). Panning never
-- animates (hypr-canvas moves windows: a glide would drag); the bar, wallpaper and screenshot overlay snap
-- (layer rule in hyprland.lua).
-- HC_SPEED: how many times faster, from Settings > Appearance (appearance.lua loads this file again after changing it)
local function animation(a) if a.speed then a.speed = a.speed / (HC_SPEED or 1) end; hl.animation(a) end

hl.curve("snap", { type = "bezier", points = { {0.16, 1}, {0.3, 1} } })    -- fast start, soft landing
hl.curve("pop",  { type = "bezier", points = { {0.34, 1.56}, {0.64, 1} } }) -- fast start, small overshoot (= hypr-canvas grow)
hl.curve("away", { type = "bezier", points = { {0.55, 0}, {0.85, 0.3} } }) -- slow start, quick exit

animation({ leaf = "global",        enabled = true,  speed = 3,   bezier = "snap" })
animation({ leaf = "windowsIn",     enabled = true,  speed = 2.2, bezier = "pop",  style = "popin 86%" })
animation({ leaf = "windowsOut",    enabled = true,  speed = 1.6, bezier = "away", style = "popin 92%" })
animation({ leaf = "windowsMove",   enabled = false })
animation({ leaf = "fade",          enabled = true,  speed = 2.2, bezier = "snap" })
animation({ leaf = "fadeIn",        enabled = true,  speed = 2.2, bezier = "snap" })
animation({ leaf = "fadeOut",       enabled = true,  speed = 1.6, bezier = "away" })
animation({ leaf = "layers",        enabled = true,  speed = 2.2, bezier = "pop" })
animation({ leaf = "layersIn",      enabled = true,  speed = 2.6, bezier = "pop",  style = "popin 92%" })
animation({ leaf = "layersOut",     enabled = true,  speed = 1.8, bezier = "away", style = "popin 96%" })
animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 2.2, bezier = "snap" })
animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.6, bezier = "away" })
animation({ leaf = "border",        enabled = true,  speed = 3,   bezier = "snap" })  -- focus fades between windows
animation({ leaf = "borderangle",   enabled = false })
animation({ leaf = "fadeShadow",    enabled = true,  speed = 3,   bezier = "snap" })
animation({ leaf = "fadeSwitch",    enabled = true,  speed = 3,   bezier = "snap" })  -- opacity on focus change
animation({ leaf = "workspaces",    enabled = false })
