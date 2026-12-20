-- Reads JSON files for keybinds.lua and appearance.lua (Hyprland's Lua has no reader of its own).
local function decode(s)
    local at = 1
    local function fail(what) error(what .. " at character " .. at, 0) end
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

-- a file as a table; nil when there is none, an error when it is broken
return function(path)
    local f = io.open(path)
    if not f then return nil end
    local s = f:read("a")
    f:close()
    local ok, got = pcall(decode, s)
    if not ok then error(path:match("[^/]*$") .. ": " .. got, 0) end
    return got
end
