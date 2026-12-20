-- The part of VISE's script interface that CompletionistVI and VISE's UI kit use.
-- `host` holds the functions written in C++ (mod.cpp).
local host = ...
local modules, loaded = host.modules, {}

local function to_text(...)
    local out = table.create(select("#", ...))
    for i = 1, select("#", ...) do
        out[i] = tostring((select(i, ...)))
    end
    return table.concat(out, " ")
end

-- The controller's buttons as the system has them, under the names VISE uses.
local PAD = { L3 = 0x2, R3 = 0x4, LS = 0x2, RS = 0x4, DPAD_UP = 0x10, DPAD_RIGHT = 0x20, DPAD_DOWN = 0x40, DPAD_LEFT = 0x80,
    LB = 0x400, RB = 0x800, Y = 0x1000, B = 0x2000, A = 0x4000, X = 0x8000 }
local pad_now = nil -- read once in a tick

function print(...)
    host.log(to_text(...))
end

function require(name)
    name = string.match(name, "([%w_]+)$") or name
    local m = loaded[name]
    if m == nil then
        local f = host.load(name)
        if f == nil then
            error("no module " .. name, 2)
        end
        m = f()
        loaded[name] = if m == nil then true else m
    end
    return m
end

-- JSON, for the saved settings and ticks -------------------------------------------
local ESCAPE = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
local UNESCAPE = { n = "\n", r = "\r", t = "\t", b = "\b", f = "\f" }

local function encode(v, out)
    local t = type(v)
    if t == "table" then
        if #v > 0 then
            table.insert(out, "[")
            for i, e in ipairs(v) do
                if i > 1 then
                    table.insert(out, ",")
                end
                encode(e, out)
            end
            table.insert(out, "]")
        else
            local keys = {}
            for k in pairs(v) do
                table.insert(keys, tostring(k))
            end
            table.sort(keys)
            table.insert(out, "{")
            for i, k in ipairs(keys) do
                if i > 1 then
                    table.insert(out, ",")
                end
                encode(k, out)
                table.insert(out, ":")
                encode(v[k], out)
            end
            table.insert(out, "}")
        end
    elseif t == "string" then
        table.insert(out, '"' .. string.gsub(string.gsub(v, '["\\\n\r\t]', ESCAPE), "%c", function(c)
            return string.format("\\u%04x", string.byte(c))
        end) .. '"')
    elseif t == "boolean" or (t == "number" and v == v and math.abs(v) ~= math.huge) then
        table.insert(out, tostring(v))
    else
        error("cannot save a " .. t)
    end
end

local function decode(s)
    local at = 1
    local function skip()
        at = string.find(s, "[^ \t\r\n]", at) or #s + 1
        return string.sub(s, at, at)
    end
    local value
    local function text()
        local out = {}
        at += 1
        while true do
            local e = string.find(s, '["\\]', at) or error("text without an end")
            table.insert(out, string.sub(s, at, e - 1))
            if string.sub(s, e, e) == '"' then
                at = e + 1
                return table.concat(out)
            end
            local c = string.sub(s, e + 1, e + 1)
            if c == "u" then
                table.insert(out, utf8.char(tonumber(string.sub(s, e + 2, e + 5), 16) or error("bad escape")))
                at = e + 6
            else
                table.insert(out, UNESCAPE[c] or c)
                at = e + 2
            end
        end
    end
    function value(depth)
        assert(depth < 20, "too deep")
        local c = skip()
        if c == "{" or c == "[" then
            local out, close = {}, if c == "{" then "}" else "]"
            at += 1
            if skip() == close then
                at += 1
                return out
            end
            while true do
                if c == "{" then
                    assert(skip() == '"', "a name is missing")
                    local k = text()
                    assert(skip() == ":", "a colon is missing")
                    at += 1
                    out[k] = value(depth + 1)
                else
                    table.insert(out, (value(depth + 1)))
                end
                local n = skip()
                at += 1
                if n == close then
                    return out
                end
                assert(n == ",", "a comma is missing")
            end
        elseif c == '"' then
            return text()
        end
        local word = string.match(s, "^[%w%+%-%.]+", at) or error("not JSON")
        at += #word
        if word == "true" then
            return true
        elseif word == "false" then
            return false
        elseif word == "null" then
            return nil
        end
        return tonumber(word) or error("not JSON")
    end
    local v = value(0)
    assert(skip() == "", "more after the end")
    return v
end

local store = {}
do
    local text = host.saved()
    if text ~= "" then
        local ok, v = pcall(decode, text)
        if ok and type(v) == "table" then
            store = v
        else
            host.log("the saved file is damaged (" .. tostring(v) .. "): it is left alone, nothing will be saved")
            store = nil
        end
    end
end
local kept = store or {}
-- Everything that changed in a tick is saved at its end, in one go: the file never has half of a change, and the memory
-- for it is only needed once. Refused (no memory, during the start)? Then again a second later.
local changed, pause = false, 0
local function commit(): boolean
    changed = store ~= nil
    return changed
end
local function save_changes()
    if not changed then
        return
    elseif pause > 0 then
        pause -= 1
        return
    end
    local ok, done = pcall(function()
        local out = {}
        encode(kept, out)
        return host.save(table.concat(out))
    end)
    if ok and done == true then
        changed = false
    else
        pause = 60
        host.log("could not save, trying again: " .. tostring(done))
    end
end
local function copy(v)
    if type(v) ~= "table" then
        return v
    end
    local out = {}
    for k, e in pairs(v) do
        out[k] = copy(e)
    end
    return out
end

-- What VISE offers -------------------------------------------------------------------
local ticks, unloads, events = {}, {}, {}
local ATLAS = "0x434F4D504C455445" -- the letter sheet's made-up dictionary
local SPRITE = "0x9F47B86CD5A28148"
local IN_DICT = "0x42128CC45D5AE796"
local call, draw = host.call, host.draw

vise = {
    platform = "ps5",
    log = host.log,
    joaat = host.joaat,
    on_tick = function(f)
        table.insert(ticks, f)
    end,
    on_unload = function(f)
        table.insert(unloads, f)
    end,
    native = {
        available = function()
            return true
        end,
        resolve = host.resolve,
        call = function(name, sig, ...)
            if name == SPRITE and (...) == ATLAS then
                return draw(select(3, ...))
            elseif name == IN_DICT and (...) == ATLAS then
                return true
            end
            return call(name, sig, ...)
        end,
    },
    gameui = {
        own_text = true, -- "text" in a signature works
        art_rows = { 920, 1024 }, -- where the menu's picture starts in the letter sheet, and how high that is
        picture_load = function(file)
            local ours = string.find(file, "completionist_art", 1, true) -- under the letters (gen.py)
            if (ours or string.find(file, "ui_kit_atlas", 1, true)) and host.has_atlas() then
                return ATLAS
            end
            return false, "there is no picture " .. file
        end,
    },
    input = {
        is_down = function()
            return false
        end,
        pad_is_down = function(b)
            pad_now = pad_now or host.pad()
            return bit32.btest(pad_now, PAD[b] or 0)
        end,
        pad_connected = function()
            local _, there = host.pad()
            return there
        end,
        pad_axis = function()
            return 0
        end,
    },
    events = {
        on = function(name, f)
            events[name] = events[name] or {}
            table.insert(events[name], f)
            return #events[name]
        end,
        emit = function(name, p)
            for _, f in ipairs(events[name] or {}) do
                f(copy(p))
            end
            return #(events[name] or {})
        end,
    },
    storage = {
        get = function(k)
            return copy(kept[k])
        end,
        set = function(k, v)
            kept[k] = copy(v)
            return commit()
        end,
        remove = function(k)
            kept[k] = nil
            return commit()
        end,
    },
}

local faults = 0
local rest = {} -- what the mod still has to do before it goes
return function(dt)
    pad_now = nil
    for _, f in ipairs(ticks) do
        local ok, why = xpcall(f, function(e)
            return tostring(e) .. "\n" .. debug.traceback()
        end, dt)
        if not ok then
            faults += 1
            host.log("the mod failed: " .. tostring(why))
            if faults >= 5 then
                save_changes()
                error("too many failures")
            end
        end
    end
    save_changes()
end, function() -- again and again, until it says true
    for i = #unloads, 1, -1 do
        local ok, more = pcall(unloads[i], "removed")
        table.remove(unloads, i)
        if ok and type(more) == "function" then
            table.insert(rest, more)
        end
    end
    for i = #rest, 1, -1 do
        local ok, done = pcall(rest[i])
        if not ok or done then
            table.remove(rest, i)
        end
    end
    pause = 0
    save_changes()
    return #rest == 0
end
