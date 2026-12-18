--!strict
-- The pins of CompletionistVI on the game's map: a circle, the icon of its list (grey when found) and its name.
-- Where the game can't take icons or names of our own, the pin is the game's plain search area.

local GameUI: any = require("game_ui")
local ICONS: { [string]: string } = require("completionist_icons") :: any

local AREA_STYLE = 0xDE4F6F5C -- the game's own purple search area
local FADED = 0x3E96B5A9 -- the game's own look for a pin: 0.75 of the size, 0.45 of the alpha, nothing else
local FAR = 0xEECD11C8 -- the game's own range for shops: on the minimap up to 300 m away. A search area only shows up to 35 m
local N, SIZE = 48, 64 -- an icon, and the pin around it, in pixels
local AB = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+-"
local LOOKS = {
    to_find = { pin = { 255, 121, 210 }, ink = { 30, 20, 50 } },
    found = { pin = { 160, 160, 168 }, ink = { 84, 84, 92 } },
}

local pins = {}

-- What the game gives us to make them with (the tests put their own here).
pins.api = {
    sprite = GameUI.map.sprite,
    style = GameUI.map.style,
    direct = function(): boolean
        local g: any = (vise :: any).gameui
        return g ~= nil and g.own_text == true
    end,
    text = function(words: string): any
        local g: any = (vise :: any).gameui
        return g ~= nil and g.text_key ~= nil and g.text_key(words)
    end,
    release = function(key: number)
        (vise :: any).gameui.text_key_release(key)
    end,
}

local styles: { [string]: number } = {}
local refused: { [string]: boolean } = {} -- asked for and not given: not again for this list
local keys: { [number]: number } = {} -- the name of each pin that has one
local said: { [string]: boolean } = {}

local function say_once(what: string, why: any)
    if not said[what] then
        said[what] = true
        vise.log("completionist: " .. what .. ": " .. tostring(why))
    end
end

-- The picture of a pin: the frame with the icon in it, as RGBA bytes. VISE stops a script that takes too many
-- steps in one tick, so the pixels are turned into colours by gsub, not one at a time.
function pins.picture(icon: string, found: boolean): string
    local look = if found then LOOKS.found else LOOKS.to_find
    local inks: { [number]: string } = {}
    for v = 0, 3 do
        local c = {}
        for i = 1, 3 do
            c[i] = math.round(look.pin[i] + (look.ink[i] - look.pin[i]) * v / 3)
        end
        inks[v] = string.char(c[1], c[2], c[3])
    end
    local one, three = {}, {} -- the pixel of a frame's character, the three of an icon's
    for i = 0, #AB - 1 do
        local c = string.sub(AB, i + 1, i + 1)
        one[c] = inks[i % 4] .. string.char(math.min(i // 4, 3) * 85)
        three[c] = inks[i // 16] .. "\255" .. inks[i // 4 % 4] .. "\255" .. inks[i % 4] .. "\255"
    end
    local frame = string.gsub(ICONS.frame, ".", one)
    local inner = string.gsub(icon, ".", three)
    local edge, row, wide = (SIZE - N) // 2, SIZE * 4, N * 4
    local out = { string.sub(frame, 1, edge * row) }
    for y = 0, N - 1 do
        local at = (edge + y) * row
        table.insert(out, string.sub(frame, at + 1, at + edge * 4))
        table.insert(out, string.sub(inner, y * wide + 1, (y + 1) * wide))
        table.insert(out, string.sub(frame, at + edge * 4 + wide + 1, at + row))
    end
    table.insert(out, string.sub(frame, (edge + N) * row + 1))
    return table.concat(out)
end

-- A new icon takes memory for its picture, and VISE only frees memory between ticks (8 MB for a script, which stops
-- when it wants more): one new icon a tick, and only with room to spare.
local FULL = 7168 -- KB: VISE cleans up after the tick from here on
local fresh = false -- an icon was made in this tick

function pins.full(): boolean
    return gcinfo() > FULL
end

-- False: this pin has to wait for the next tick.
function pins.ready(list: string, found: boolean): boolean
    local name = "completionist_" .. list .. (if found then "_found" else "")
    if styles[name] ~= nil or refused[name] or ICONS[list] == nil then
        return true
    end
    return pins.api.direct() or (not fresh and not pins.full())
end

local function style_of(list: string, found: boolean): number?
    local name = "completionist_" .. list .. (if found then "_found" else "")
    if styles[name] ~= nil or refused[name] or ICONS[list] == nil then
        return styles[name]
    end
    if pins.api.direct() then -- PS5: it takes no pictures of ours
        say_once("no map icons of our own", "PS5")
        return nil
    end
    refused[name], fresh = true, true
    local ok, sprite, why = pcall(pins.api.sprite, name, { rgba = pins.picture(ICONS[list], found), width = SIZE, height = SIZE })
    if not ok or type(sprite) ~= "number" then
        say_once("no map icons of our own", why or sprite)
        return nil
    end
    local ok2, style, why2 = pcall(pins.api.style, name, { parent = AREA_STYLE, sprite = sprite, sprite_color = 0xFFFFFF })
    if not ok2 or type(style) ~= "number" then
        say_once("no map styles of our own", why2 or style)
        return nil
    end
    styles[name], refused[name] = style, nil
    vise.log("completionist: map icon " .. name)
    return style
end

-- A new list goes on the map: what the game refused before may work now.
function pins.again()
    table.clear(refused)
end

-- Do found pins of this list get a grey icon of their own?
function pins.has_icons(list: string): boolean
    return style_of(list, true) ~= nil
end

-- Puts a pin on the map. Its id, or nil when the game takes no more.
function pins.add(list: string, name: string, found: boolean, x: number, y: number, z: number, r: number): number?
    local function area(style: number): number?
        local ok, id = pcall(vise.native.call, "MAP::BLIP_ADD_FOR_RADIUS", "u32,v3,f32,b->i32", style, x, y, z, if found then 1 else r, false)
        return if ok and type(id) == "number" and id ~= 0 then id else nil
    end
    local style = style_of(list, found)
    local id = if style ~= nil then area(style) else nil
    if id == nil then
        id = area(AREA_STYLE)
    end
    if id == nil then
        return nil
    end
    if found and style == nil then -- no grey icon: small and faded
        local ok, done = pcall(vise.native.call, "MAP::BLIP_ADD_MODIFIER", "i32,u32->b", id, FADED)
        if not ok or done ~= true then
            say_once("found pins look like the others", done)
        end
    end
    if pins.api.direct() then -- PS5
        pcall(vise.native.call, "MAP::_BLIP_SET_TEXT", "i32,text->", id, name)
        return id
    end
    local ok, key, why = pcall(pins.api.text, name)
    if ok and type(key) == "number" and key ~= 0 then
        if keys[id] ~= nil then
            pcall(pins.api.release, keys[id])
        end
        keys[id] = key
        pcall(vise.native.call, "MAP::_BLIP_SET_TEXT_BY_HASH", "i32,u32->", id, key)
    else
        say_once("no names on the map", why or key)
    end
    return id
end

-- The game only removes a pin while the script that made it runs. GameUI tries the others again on every tick;
-- these are the ones that were still there.
local staying: { [number]: boolean } = {}

local function there(id: number): boolean
    local ok, x, y = pcall(vise.native.call, "MAP::GET_BLIP_COORDS", "i32->v3", id)
    return ok and type(x) == "number" and (x ~= 0 or y ~= 0)
end

-- This pin shows on the minimap from further away.
function pins.far(id: number)
    local ok, done = pcall(vise.native.call, "MAP::BLIP_ADD_MODIFIER", "i32,u32->b", id, FAR)
    if not ok or done ~= true then
        say_once("pins only show on the minimap up close", done)
    end
end

-- Loading a save takes all pins away.
function pins.gone(id: number): boolean
    return not there(id)
end

-- Every tick: forget those that are gone, as the game may give their numbers to its own pins.
function pins.tick()
    fresh = false
    for id in pairs(staying) do
        if not there(id) then
            staying[id] = nil
        end
    end
end

-- When the mod goes: removes what is left. True when nothing is; until then, call it under another script.
function pins.sweep(): boolean
    pins.tick()
    for id in pairs(staying) do
        local b = buffer.create(4)
        buffer.writei32(b, 0, id)
        if pcall(vise.native.call, "MAP::REMOVE_BLIP", "buf->", b) and buffer.readi32(b, 0) == 0 then
            staying[id] = nil
        end
    end
    return next(staying) == nil
end

function pins.remove(id: number)
    GameUI.remove_blip(id)
    if there(id) then
        staying[id] = true
    end
    if keys[id] ~= nil then
        pcall(pins.api.release, keys[id])
        keys[id] = nil
    end
end

return pins
