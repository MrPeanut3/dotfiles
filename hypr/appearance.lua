-- What Settings > Appearance changes about windows and animations: "windows" and "motion" in ~/.config/hyprland-config/appearance.json
-- ($HC_APPEARANCE overrides it: tests). The colours in that file are bin/palette.py's.
--   { "windows": { "inactive": 0.16, "blur": true, "shadow": true, "round": 0 }, "motion": { "on": true, "speed": 1 } }
-- hyprland.lua calls apply() after local.lua with only what was changed; Settings calls apply(true) after a change, which also puts
-- back what is no longer in the file.
local home = os.getenv("HOME")
local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or (home .. "/.config/hypr/hc")
local read = dofile(here .. "/json.lua")
local M = {}

-- as in look.lua
local usual = { windows = { inactive = 0.16, blur = true, shadow = true, round = 0 }, motion = { on = true, speed = 1 } }

local function number(v, low, high) v = tonumber(v); return v and math.max(low, math.min(high, v)) end

function M.apply(all)
    local file = read(os.getenv("HC_APPEARANCE") or (home .. "/.config/hyprland-config/appearance.json")) or {}
    local function of(group, key)
        local v = (file[group] or {})[key]
        if v == nil and all then v = usual[group][key] end
        return v
    end
    local see, round = number(of("windows", "inactive"), 0, 0.5), number(of("windows", "round"), 0, 24)
    local blur, shadow = of("windows", "blur"), of("windows", "shadow")
    if see then hl.config({ decoration = { inactive_opacity = 1 - see } }) end
    if round then hl.config({ decoration = { rounding = math.floor(round) } }) end
    if blur ~= nil then hl.config({ decoration = { blur = { enabled = blur } } }) end
    if shadow ~= nil then hl.config({ decoration = { shadow = { enabled = shadow } } }) end

    local on, speed = of("motion", "on"), number(of("motion", "speed"), 0.25, 4)
    if on ~= nil then hl.config({ animations = { enabled = on } }) end
    if speed and speed ~= (HC_SPEED or 1) then
        HC_SPEED = speed                -- global: animations.lua reads it
        dofile(here .. "/animations.lua")
    end
end

return M
