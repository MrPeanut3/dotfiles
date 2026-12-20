-- What the other Settings pages change in Hyprland: "input", "displays" and "startup" in ~/.config/hyprland-config/settings.json
-- ($HC_SETTINGS overrides it: tests). The rest of that file belongs to the shell (quickshell/Config.qml).
--   { "input": { "layout": "us", "numlock": true, "rate": 25, "delay": 600, "speed": 0, "accel": false, "natural": false, "padNatural": true },
--     "displays": { "DP-1": { "size": "2560x1440", "hz": "143.97", "x": 0, "y": 0, "scale": 1, "turn": 0 } }, "startup": { "apps": ["firefox"] } }
-- hyprland.lua calls apply() and start() after local.lua; Settings calls apply("input") or apply("displays") after a change.
local home = os.getenv("HOME")
local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or (home .. "/.config/hypr/hc")
local read = dofile(here .. "/json.lua")
local M = {}

local function file() return read(os.getenv("HC_SETTINGS") or (home .. "/.config/hyprland-config/settings.json")) or {} end

local function input(i)
    local t = { kb_layout = i.layout, numlock_by_default = i.numlock, repeat_rate = i.rate, repeat_delay = i.delay, sensitivity = i.speed, natural_scroll = i.natural }
    if i.layout then t.kb_variant = "" end              -- a variant belongs to the layout that was there before
    if i.accel ~= nil then t.accel_profile = i.accel and "adaptive" or "flat" end
    if i.padNatural ~= nil then t.touchpad = { natural_scroll = i.padNatural } end
    if next(t) then hl.config({ input = t }) end
end

-- also used to go back to what was there (Settings > Display, "Revert")
function M.displays(list)
    for name, d in pairs(list) do
        if d.size then
            hl.monitor({ output = name, mode = d.size .. "@" .. d.hz, position = string.format("%dx%d", d.x, d.y), scale = d.scale, transform = d.turn })
        end
    end
end

function M.apply(only)
    local f = file()
    if only ~= "displays" then input(f.input or {}) end
    if only ~= "input" then M.displays(f.displays or {}) end
    if only then return end
    local p = io.open(home .. "/.config/hyprland-config/primary")       -- the mouse starts on the primary display
    local name = p and p:read("l")
    if p then p:close() end
    if name and name ~= "" then hl.config({ cursor = { default_monitor = name } }) end
end

-- startup applications
function M.start()
    local apps = (file().startup or {}).apps or {}
    if #apps == 0 then return end
    hl.on("hyprland.start", function()
        for _, id in ipairs(apps) do hl.exec_cmd("gtk-launch '" .. id:gsub("'", "'\\''") .. "'") end
    end)
end

return M
