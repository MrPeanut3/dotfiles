-- Every keyboard shortcut. The defaults and what each action runs are in keybinds.json next to this file; a person's own changes are in
-- ~/.config/hyprland-config/keybinds.json ($HC_KEYBINDS overrides it: tests), written by Settings > Keybinds:
--   { "changed": { "<id>": { "keys": ..., "do": [kind, what], "off": true } }, "added": [ { "id", "keys", "do", "off" } ] }
-- hyprland.lua calls defaults() early and user() last, after local.lua. Settings calls user() again after a change, which takes back
-- what the last user() did first; a whole `hyprctl reload` would turn floating windows into tiled ones.
local home = os.getenv("HOME")
local qs = os.getenv("HC_QS") or "qs -c hyprland-config"                              -- HC_QS, HC_CANVAS: test/headless.sh
local canvas = os.getenv("HC_CANVAS") or (home .. "/.local/bin/hypr-canvas")
local userFile = os.getenv("HC_KEYBINDS") or (home .. "/.config/hyprland-config/keybinds.json")
local M = {}

---------------- JSON (Hyprland's Lua has no reader of its own) ----------------
local function decode(s)
    local at = 1
    local function fail(what) error("keybinds: " .. what .. " at character " .. at, 0) end
    local function skip() at = s:find("[^ \t\r\n]", at) or #s + 1 end
    local escapes = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
    local value
    local function text()
        local out = {}
        at = at + 1
        while true do
            local stop = s:find('["\\]', at) or fail("unfinished text")
            out[#out + 1] = s:sub(at, stop - 1)
            if s:sub(stop, stop) == '"' then at = stop + 1; return table.concat(out) end
            local e = s:sub(stop + 1, stop + 1)
            if e == "u" then
                out[#out + 1] = utf8.char(tonumber(s:sub(stop + 2, stop + 5), 16) or fail("bad \\u")); at = stop + 6
            else
                out[#out + 1] = escapes[e] or fail("bad escape"); at = stop + 2
            end
        end
    end
    local function list(close, item)
        at = at + 1; skip()
        if s:sub(at, at) == close then at = at + 1; return end
        while true do
            item(); skip()
            local c = s:sub(at, at)
            at = at + 1
            if c == close then return elseif c ~= "," then fail("expected , or " .. close) end
            skip()
        end
    end
    function value()
        skip()
        local c = s:sub(at, at)
        if c == '"' then return text() end
        if c == "{" then
            local t = {}
            list("}", function()
                if s:sub(at, at) ~= '"' then fail("expected a name") end
                local k = text(); skip()
                if s:sub(at, at) ~= ":" then fail("expected :") end
                at = at + 1; t[k] = value()
            end)
            return t
        end
        if c == "[" then local t = {}; list("]", function() t[#t + 1] = value() end); return t end
        for word, v in pairs({ ["true"] = true, ["false"] = false, null = "null" }) do
            if s:sub(at, at + #word - 1) == word then at = at + #word; if v == "null" then return nil end; return v end
        end
        local n = s:match("^-?%d+%.?%d*[eE]?[+-]?%d*", at)
        if not n then fail("unexpected character") end
        at = at + #n
        return tonumber(n)
    end
    local v = value()
    skip()
    if at <= #s then fail("something after the end") end
    return v
end

local function read(path)
    local f = io.open(path)
    if not f then return nil end
    local s = f:read("a")
    f:close()
    return decode(s)
end

---------------- actions ----------------
local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or (home .. "/.config/hypr/hc")
local base = read(here .. "/keybinds.json") or error("keybinds.json is missing next to keybinds.lua", 0)
local options, defaults = {}, {}
for _, a in ipairs(base.actions) do options[a.kind] = a.options or {} end
for _, d in ipairs(base.defaults) do d.id = d.id or (d["do"][1] .. "." .. d["do"][2]); defaults[d.id] = d end

local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
local special = {
    close = function() return hl.dsp.window.close() end,
    drag = function() return hl.dsp.window.drag() end,
    resize = function() return hl.dsp.window.resize() end,
    exit = function() return hl.dsp.exit() end,
}

local function bind(keys, action)
    local kind, what = action[1], action[2]
    if kind == "app" then hl.bind(keys, hl.dsp.exec_cmd("gtk-launch " .. quote(what))); return end
    if kind == "command" then hl.bind(keys, hl.dsp.exec_cmd(what)); return end
    local o = options[kind] and options[kind][what]
    if not o then error("unknown action " .. tostring(kind) .. " " .. tostring(what), 0) end
    if o.special == "pan-drag" then       -- held: press starts it, release ends it
        hl.bind(keys, hl.dsp.exec_cmd(canvas .. " drag-start pan"))
        hl.bind(keys, hl.dsp.exec_cmd(canvas .. " drag-end"), { release = true })
        return
    end
    local run
    if o.special then run = special[o.special]()
    elseif o.canvas then run = hl.dsp.exec_cmd(canvas .. " " .. o.canvas)
    elseif o.shell then run = hl.dsp.exec_cmd(qs .. " ipc call shell " .. o.shell)
    -- a word appended to a file that the shell follows (a few ms); `qs ipc call` per notch was a whole Qt process, 100-250 ms and uneven
    elseif o.fractal then run = hl.dsp.exec_cmd('echo ' .. o.fractal .. ' >> "$XDG_RUNTIME_DIR/hc-fzoom"')
    else run = hl.dsp.exec_cmd((o.exec:gsub("^~", home))) end
    local opts = { repeating = o["repeat"], locked = o.locked, mouse = o.mouse }
    if next(opts) then hl.bind(keys, run, opts) else hl.bind(keys, run) end
end

---------------- binding ----------------
function M.defaults() for _, d in ipairs(base.defaults) do bind(d.keys, d["do"]) end end

function M.user()
    local user = read(userFile) or {}             -- read first: a broken file changes nothing
    local last = HC_KEYS or { bound = {}, gone = {} }
    for _, keys in ipairs(last.bound) do pcall(hl.unbind, keys) end
    for _, id in ipairs(last.gone) do if defaults[id] then bind(defaults[id].keys, defaults[id]["do"]) end end

    local now, new, wrong = { bound = {}, gone = {} }, {}, {}
    HC_KEYS = now                                 -- global: the next user() may come from another `hyprctl eval`
    for id, c in pairs(user.changed or {}) do
        local d = defaults[id]
        if d then                                 -- (a default that no longer exists is left alone)
            pcall(hl.unbind, d.keys)
            now.gone[#now.gone + 1] = id
            if not c.off then new[#new + 1] = { c.keys or d.keys, c["do"] or d["do"] } end
        end
    end
    for _, a in ipairs(user.added or {}) do if not a.off then new[#new + 1] = { a.keys, a["do"] } end end
    for _, n in ipairs(new) do pcall(hl.unbind, n[1]) end          -- a person's own shortcut replaces whatever had those keys
    for _, n in ipairs(new) do
        local ok, err = pcall(bind, n[1], n[2])
        if ok then now.bound[#now.bound + 1] = n[1] else wrong[#wrong + 1] = n[1] .. ": " .. tostring(err) end
    end
    if #wrong > 0 then error(table.concat(wrong, "; "), 0) end
end

return M
