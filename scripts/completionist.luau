--!strict
-- CompletionistVI: the game's Progress pages in one menu. Pick a spot and the
-- game sets it as your destination, with its own pin and route. Needs VISE 0.6.0 or newer.
--
-- Open: F3, or R3 + D-pad down. Both can be changed on the Settings page.
-- The PS5 version runs this same file (ps5/mod).

local UI = require("ui_kit")
local GameUI = require("game_ui")
local DATA = require("completionist_data")
local EXTRA = require("completionist_extra")
local ACTIVITIES = require("completionist_activities")
local MORE = require("completionist_more")
local ANIMALS = require("completionist_animals")
local LISTS = require("completionist_lists")
local PINS: any = require("completionist_pins")
local LOOK: any = require("completionist_look")
local PAGES: { any } = require("completionist_lines")
-- Luau allows 200 names at the top of a file: what came later shares this one.
local parts: any = { trophies = require("completionist_trophies"), session = require("completionist_session"),
    search = require("completionist_search"), box = require("completionist_box"),
    sort = require("completionist_sort") }
local Draw, Input = UI.draw, UI.input

local ARRIVE = 12 -- metres
local VERSION = "1.6.0"

-- Other languages -------------------------------------------------------------------
-- Letters the menu's font lacks are written plainly (the font has é, ñ, ü but not á, ș, ț...).
local PLAIN: { [string]: string } = { ["á"] = "a", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["Á"] = "A", ["É"] = "E", ["Í"] = "I",
    ["Ó"] = "O", ["Ú"] = "U", ["Ñ"] = "N", ["¿"] = "", ["¡"] = "", ["ă"] = "a", ["â"] = "a", ["î"] = "i", ["ș"] = "s", ["ț"] = "t",
    ["ß"] = "ss", ["Ä"] = "Ae", ["Ö"] = "Oe", ["Ü"] = "Ue",
    ["ã"] = "a", ["õ"] = "o", ["ê"] = "e", ["ô"] = "o", ["Ã"] = "A", ["Õ"] = "O", ["Ê"] = "E", ["Ô"] = "O",
    ["ş"] = "s", ["ţ"] = "t", ["Ă"] = "A", ["Â"] = "A", ["Î"] = "I", ["Ș"] = "S", ["Ț"] = "T", ["Ş"] = "S", ["Ţ"] = "T" }
local function fold(s: string): string
    return (string.gsub(s, "[\xC2-\xDF][\x80-\xBF]", PLAIN)) -- a letter that is not in PLAIN stays
end
-- The same for a title in capitals: string.upper leaves ä, ö, ü and ç small, and the font has no big ones.
local function capitals(s: string): string
    return string.upper((string.gsub(s, "\xC3[\xA4\xA7\xB6\xBC]", { ["ä"] = "ae", ["ç"] = "c", ["ö"] = "oe", ["ü"] = "ue" })))
end
local words: { [string]: string }? = nil
local function use_language(id: string)
    -- Only the language in use is loaded, and folded where it is.
    local t: { [string]: string }? = if id == "es" then require("completionist_lang_es")
        elseif id == "ro" then require("completionist_lang_ro")
        elseif id == "de" then require("completionist_lang_de")
        elseif id == "pt" then require("completionist_lang_pt") else nil
    if t ~= nil then
        for k, v in pairs(t) do
            t[k] = fold(v)
        end
    end
    words = t
end
-- The menu's text in the language picked. English text that has no translation stays.
local function L(s: string): string
    local w = words
    if w == nil then
        return s
    end
    local found = w[s]
    if found ~= nil then
        return found
    end
    local head, rest = string.match(s, "^(%a+: )(.+)$") -- "Set: ...", "Challenge: ..."
    if head ~= nil and w[head] ~= nil then
        return w[head] .. rest
    end
    return s
end
local function F(text: string, ...: any): string
    return string.format(L(text), ...)
end

type Spot = { cat: any, id: string, x: number, y: number, z: number, name: string, dist: number,
    key: number?, stat: { number }?, both: boolean?, burnt: string?, note: string?, left: string?,
    code: string?, areas: { number }?,
    names: { number }?, nowhere: boolean?, kept: boolean? } -- names: what the game calls it; nowhere: no known place; areas: x, y, z, radius for each place an animal lives

local function log(s: string)
    vise.log("completionist: " .. s)
end

-- Settings ----------------------------------------------------------------------
-- Each: what it is called, its choices (value, text) and what it does.

local PADS: { [string]: { string } } = {
    down = { "R3", "DPAD_DOWN" }, up = { "R3", "DPAD_UP" }, left = { "R3", "DPAD_LEFT" }, right = { "R3", "DPAD_RIGHT" }, sticks = { "L3", "R3" },
}
local SETTINGS: { any } = {
    { id = "key", name = "Keyboard Shortcut", start = "F3", hint = "The key that opens and closes this menu.",
        choices = { { "F3", "F3" }, { "F4", "F4" }, { "F6", "F6" }, { "F8", "F8" }, { "F9", "F9" }, { "F11", "F11" }, { "HOME", "Home" }, { "END", "End" } } },
    { id = "pad", name = "Controller Shortcut", start = "down", hint = "Opens and closes this menu. Hold the stick in, then press the second button.",
        choices = { { "down", "R3 + Down" }, { "up", "R3 + Up" }, { "left", "R3 + Left" }, { "right", "R3 + Right" }, { "sticks", "L3 + R3" } } },
    { id = "near_key", name = "Nearest: Keyboard", start = "off", hint = "A key that sends you to the closest spot still to find: of your lists on the map, or else of all that counts for 100%. Press it again for the next one.",
        choices = { { "off", "Off" }, { "F3", "F3" }, { "F4", "F4" }, { "F6", "F6" }, { "F8", "F8" }, { "F9", "F9" }, { "F11", "F11" }, { "HOME", "Home" }, { "END", "End" } } },
    { id = "near_pad", name = "Nearest: Controller", start = "up", hint = "Sends you to the closest spot still to find, with this menu closed: of your lists on the map, or else of all that counts for 100%. Press it again for the next one.",
        choices = { { "off", "Off" }, { "down", "R3 + Down" }, { "up", "R3 + Up" }, { "left", "R3 + Left" }, { "right", "R3 + Right" }, { "sticks", "L3 + R3" } } },
    { id = "hint", name = "Hint Area", start = 0, choices = { -- how far the circle reaches; 0: none
        { 150, "150 m", "Hidden things only get a wide circle to search. Stuck? Press right on a spot in its list to see exactly where it is." },
        { 100, "100 m", "Hidden things only get a circle to search. Stuck? Press right on a spot in its list to see exactly where it is." },
        { 50, "50 m", "Hidden things only get a small circle to search. Stuck? Press right on a spot in its list to see exactly where it is." },
        { 25, "25 m", "Hidden things only get a small circle to search. Stuck? Press right on a spot in its list to see exactly where it is." },
        { 10, "10 m", "Hidden things only get a small circle to search. Stuck? Press right on a spot in its list to see exactly where it is." },
        { 5, "5 m", "Hidden things only get a small circle to search. Stuck? Press right on a spot in its list to see exactly where it is." },
        { 0, "Exact spot", "Routes and distances lead to the exact spot." } } },
    { id = "reach", name = "Nearby on Minimap", start = 100, hint = "Collectibles you have not found yet show on the minimap, and on the map, when you are this close. Short: you still do the searching.",
        choices = { { 0, "Off" }, { 10, "10 m" }, { 25, "25 m" }, { 50, "50 m" }, { 100, "100 m" }, { 200, "200 m" }, { 300, "300 m" } } },
    { id = "say", name = "Nearby Messages", start = true, choices = { { true, "On", "A message too, when one of them comes on the minimap." }, { false, "Off", "Only the minimap, no messages." } } },
    { id = "go_on", name = "Auto Next Destination", start = true, choices = {
        { true, "On", "When you find the spot you were sent to, the closest one of the same kind becomes your new destination." },
        { false, "Off", "When you find the spot you were sent to, the route ends. You pick the next one yourself." } } },
    { id = "tour", name = "Tour Length", start = 10, hint = "A tour leads you past the closest spots of one kind, one after the other. This is how many stops it has.",
        choices = { { 5, "5 stops" }, { 10, "10 stops" }, { 15, "15 stops" }, { 20, "20 stops" } } },
    { id = "shown", name = "Spots on the Map", start = 24, hint = "\"Show on map\" in a list draws its spots on the game's map. This is how many of those still to find, the closest first. Found and All show every one.",
        choices = { { 12, "12 spots" }, { 24, "24 spots" }, { 48, "48 spots" } } },
    { id = "size", name = "Circle Size", start = 60, hint = "How far the circles of tours and \"Show on map\" reach around a spot. The hint area has its own size.",
        choices = { { 30, "30 m" }, { 60, "60 m" }, { 100, "100 m" }, { 150, "150 m" } } },
    { id = "box", name = "Progress Box", start = "top", hint = "A small box on the screen: your percentage, and the count of the list you are busy with. It hides in cutscenes.",
        choices = { { "off", "Off" }, { "top", "Top" }, { "top_left", "Top left" }, { "top_right", "Top right" }, { "bottom_right", "Bottom right" } } },
    { id = "order", name = "Sort Pages", start = "plain", hint = "The order of the lines on a page. Finished ones go last when the closest to done come first.",
        choices = { { "plain", "Standard" }, { "done", "Closest to done" }, { "name", "Name" } } },
    { id = "theme", name = "Theme", start = "vice", hint = "The colours of this menu.", choices = LOOK.choices },
    { id = "glyphs", name = "Button Names", start = "auto", hint = "The names of the controller buttons in this menu.",
        choices = { { "auto", "Automatic", "PlayStation names when the controller is not an Xbox one (VISE only sees Xbox ones)." },
            { "ps", "PlayStation" }, { "xbox", "Xbox" } } },
    { id = "lang", name = "Language", start = "en", hint = "The language of this menu. Names from the game stay in English.",
        choices = { { "en", "English" }, { "es", "Español" }, { "ro", fold("Română") }, { "de", "Deutsch" }, { "pt", fold("Português (BR)") } } },
}
local PS5 = (vise :: any).platform == "ps5"
if PS5 then
    table.remove(SETTINGS, 3) -- no keyboard
    table.remove(SETTINGS, 1)
    Input.set_device("pad")
end
local set: { [string]: any } = {}
do
    local saved = vise.storage.get("settings")
    for _, s in ipairs(SETTINGS) do
        set[s.id] = s.start
        local v = if type(saved) == "table" then saved[s.id] else nil
        for _, c in ipairs(s.choices) do
            if c[1] == v then
                set[s.id] = v
            end
        end
    end
    set.sort = if type(saved) == "table" and type(saved.sort) == "string" then saved.sort else "near" -- of the open list
    if type(saved) == "table" and saved.alert == 0 then -- before 1.3.0: no messages
        set.say = false
    end
end
-- Two shortcuts on the same buttons: the menu's stays.
function parts.clash(id: string): boolean
    return (id == "pad" or id == "near_pad") and set.pad == set.near_pad or (id == "key" or id == "near_key") and set.key ~= nil and set.key == set.near_key
end
for _, kind in ipairs({ "near_pad", "near_key" }) do
    if parts.clash(kind) then
        set[kind] = "off"
    end
end

use_language(set.lang)
LOOK.use(set.theme)

local function choice(s: any): number
    for i, c in ipairs(s.choices) do
        if c[1] == set[s.id] then
            return i
        end
    end
    return 1
end

-- PlayStation or Xbox names for the buttons (the PS5 version always has PlayStation ones).
local PS_NAMES = { accept = "\u{D7}", back = "O", alt = "Square", extra = "Triangle", tab_left = "L1", tab_right = "R1" }
local XBOX_NAMES = { accept = "A", back = "B", alt = "X", extra = "Y", tab_left = "LB", tab_right = "RB" }
local glyphs_now: string? = nil
local function use_glyphs()
    local want = set.glyphs or "auto"
    if PS5 then
        want = "ps"
    elseif want == "auto" then
        local ok, xbox = pcall(function()
            return (vise.input :: any).pad_connected()
        end)
        want = if ok and xbox == true then "xbox" else "ps"
    end
    if want ~= glyphs_now then
        glyphs_now = want
        for action, name in pairs(if want == "ps" then PS_NAMES else XBOX_NAMES) do
            Input.bind(action, nil, nil, nil, name)
        end
    end
end
use_glyphs()

-- What is saved. On PC VISE stops a script that saves a text of more than 16 KB: a long one is cut into pieces (key, key2,
-- key3 ...), and what it refuses is only logged.
function parts.keep(key: string, value: any): boolean
    local ok, done = pcall(vise.storage.set, key, value)
    if ok and done == true then
        return true
    end
    log("could not save " .. key .. (if ok then "" else ": " .. tostring(done)))
    return false
end
function parts.keep_lines(key: string, lines: { string }): boolean
    local pieces: { string }, from, size = {}, 1, 0
    for i, l in ipairs(lines) do
        if size + #l + 1 > 16000 then
            table.insert(pieces, table.concat(lines, "\n", from, i - 1))
            from, size = i, 0
        end
        size += #l + 1
    end
    table.insert(pieces, table.concat(lines, "\n", from))
    local function name(n: number): string
        return if n == 1 then key else key .. n
    end
    local had, before, now = 0, 0, 0
    local old = vise.storage.get(key)
    while type(old) == "string" do
        had += 1
        before += #old
        old = vise.storage.get(name(had + 1))
    end
    for _, piece in ipairs(pieces) do
        now += #piece
    end
    -- More lines than before only move on to the next piece, fewer only move back. So with the last piece first, or the
    -- first one first, every line is in the file at any moment, also when VISE takes no more half-way.
    local from, to, by = #pieces, 1, -1
    if now < before then
        from, to, by = 1, #pieces, 1
    end
    for i = from, to, by do
        if vise.storage.get(name(i)) ~= pieces[i] and not parts.keep(name(i), pieces[i]) then
            return false -- full, or another program has the file open: what is in it stays
        end
    end
    for n = had, #pieces + 1, -1 do
        if vise.storage.remove(name(n)) ~= true then
            return false
        end
    end
    return true
end

function parts.keep_settings()
    parts.keep("settings", set)
end

local function change(s: any, by: number)
    repeat
        set[s.id] = s.choices[(choice(s) - 1 + by) % #s.choices + 1][1]
    until not parts.clash(s.id)
    parts.keep_settings()
    log("settings: " .. s.id .. " " .. tostring(set[s.id]))
    if s.id == "lang" then
        use_language(set.lang)
    end
    if s.id == "glyphs" then
        use_glyphs()
    elseif s.id == "theme" then
        LOOK.use(set.theme)
    end
end

-- Data ------------------------------------------------------------------------

local cats: { any } = {}
local total = 0
local all_data: { any } = {}
for _, set in ipairs({ DATA, EXTRA, ACTIVITIES, MORE, ANIMALS, LISTS }) do
    for _, c in ipairs(set) do
        table.insert(all_data, c)
    end
end
local by_id: { [string]: any } = {}
for _, c in ipairs(all_data) do
    -- VISE stops a script that does too much at its start, so no L() for each of the 4,000 spots.
    local one, w = L(c.one), words or {}
    local cat = { id = c.id, name = c.name, one = c.one, hint = c.hint, spots = {} :: { Spot }, found = 0,
        live = c.live, done = c.done, more = c.more == true, areas = c.areas == true, kind = c.kind, base = c.base, keyed = false, burns = false, total = #c.spots, seen = nil :: number? }
    for i, s in ipairs(c.spots) do
        local a = s.areas
        local short = type(s[2]) == "string" -- no place of its own
        -- VISE allows 8 MB in all: a spot only gets the fields it needs, and its row goes.
        local spot: Spot = { cat = cat, id = s[1], x = if a then a[1] elseif short then 0 else s[2], y = if a then a[2] elseif short then 0 else s[3],
            z = if a then a[3] elseif short then 0 else s[4], name = w[(if short then s[2] else s[5]) or ""] or (if short then s[2] else s[5]) or (one .. " " .. i), dist = 0 }
        if short and a == nil then
            spot.nowhere = true
        end
        for field, v in pairs({ areas = a, names = s.keys, code = s.code, key = s.key, stat = s.stat, both = s.both, burnt = s.burnt, note = s.note }) do
            (spot :: any)[field] = v
        end
        c.spots[i] = false
        table.insert(cat.spots, spot)
        cat.keyed = cat.keyed or s.key ~= nil
        cat.burns = cat.burns or s.burnt ~= nil
    end
    c.spots = nil
    total += #cat.spots
    table.insert(cats, cat)
    by_id[cat.id] = cat
end

-- found: everything. ticked: what the game cannot tell us again, so it is saved (as one
-- text: VISE only takes tables of up to 1,024 entries).
local found: { [string]: boolean } = {}
local ticked: { [string]: boolean } = {}
do
    local old = vise.storage.get("found") -- before 0.2
    if type(old) == "table" then
        for id, v in pairs(old) do
            if v == true then
                ticked[id] = true
            end
        end
    end
    for id in pairs(ticked) do
        found[id] = true
    end
    local n, text = 1, vise.storage.get("ticked")
    while type(text) == "string" do -- nothing more in here: VISE counts the steps of a start, and there can be 4,000
        for id in string.gmatch(text, "[^\n]+") do
            ticked[id], found[id] = true, true
        end
        n += 1
        text = vise.storage.get("ticked" .. n)
    end
end

local function save_ticks()
    local ids = {}
    for id in pairs(ticked) do
        table.insert(ids, id)
    end
    table.sort(ids)
    if not parts.keep_lines("ticked", ids) then
        parts.unsaved = (parts.unsaved or 0) + 1 -- tried again every 5 seconds, for a while
        if parts.unsaved > 1 and not parts.told_full then
            parts.told_full = true
            UI.notify(L("Your ticks could not be saved."), { title = "CompletionistVI" })
        end
        return
    end
    parts.unsaved = nil
    if vise.storage.get("found") ~= nil then
        vise.storage.remove("found")
    end
end
if #((vise.storage.get("ticked") :: any) or "") > 16000 then
    save_ticks() -- a PS5 file from before 1.6.0: VISE on PC only reads it in pieces
end

-- Where you got a special version that has no known place: kept when the game ticks it,
-- as "id=x,y" lines. Only those the game ticks while the mod runs, never the ones it read at start.
local places: { [string]: string } = {}
do
    local kept_n = 0
    local saved = vise.storage.get("places")
    if type(saved) == "string" then
        for id, x, y in string.gmatch(saved, "([^\n=]+)=(-?[%d.]+),(-?[%d.]+)") do
            places[id] = x .. "," .. y
        end
    end
    for _, cat in ipairs(cats) do
        if cat.base == "kitcollected" then
            for _, s in ipairs(cat.spots) do
                local p = places[s.id]
                if p ~= nil and s.nowhere then
                    local x, y = string.match(p, "(.+),(.+)")
                    s.x, s.y, s.nowhere, s.kept = tonumber(x) or 0, tonumber(y) or 0, nil, true
                    kept_n += 1
                end
            end
        end
    end
    if kept_n > 0 then
        log(string.format("%d places you kept", kept_n))
    end
end

-- Everything in one list, the closest first.
local CLOSEST = 60
local near_cat: any = { id = "near", name = "Closest To You", one = "Spot", spots = {}, found = 0, total = 0, mixed = true }
do
    local seen: { [string]: boolean } = {}
    for _, cat in ipairs(cats) do
        for _, s in ipairs(cat.spots) do
            if not cat.more and not seen[s.id] then
                seen[s.id] = true
                table.insert(near_cat.spots, s)
            end
        end
    end
    for _, cat in ipairs(cats) do
        for _, s in ipairs(cat.spots) do
            if cat.more and seen[s.id] then
                (s :: any).twin = true -- counted already, in another list
            end
            seen[s.id] = true
        end
    end
    near_cat.total = #near_cat.spots
    by_id.near = near_cat
end

local function recount()
    local all = 0
    for _, s in ipairs(near_cat.spots) do
        if found[s.id] then
            all += 1
        end
    end
    near_cat.found = all
    for _, cat in ipairs(cats) do
        local n, more = 0, cat.more
        for _, s in ipairs(cat.spots) do
            if found[s.id] then
                n += 1
                if more and not (s :: any).twin then
                    all += 1
                end
            end
        end
        -- the game's own count wins where it has one
        cat.found = cat.seen or n
    end
    parts.all_found = all -- of every list, each spot once
end
recount()

local told_own: { [string]: boolean } = {} -- the note on lists the game keeps, once each
local function set_found(s: Spot, on: boolean)
    found[s.id] = if on then true else nil
    ticked[s.id] = found[s.id]
    save_ticks()
    recount()
end

-- The player ----------------------------------------------------------------------

local px, py, has_pos = 0, 0, false
local function read_player()
    if UI.hooks.player_pos == nil then
        return
    end
    local ok, x, y = pcall(UI.hooks.player_pos)
    if ok and type(x) == "number" and type(y) == "number" then
        px, py, has_pos = x, y, true
    end
end

-- With a hint area, the menu works with a circle (set.hint metres) for hidden things. The spot is somewhere in it, never in the middle.
for _, id in ipairs({ "waink", "card", "doubloon", "ocio", "watch", "playlist", "style", "book", "flamingo", "underwater", "tag", "mural", "art",
    "kirk", "wyman", "meteorite", "sit", "egg", "scoop" }) do
    by_id[id].hidden = true
end
local revealed: { [string]: boolean } = {} -- codes and exact spots the player asked for

local function vague(s: Spot): boolean
    return set.hint > 0 and s.cat.hidden == true and not revealed[s.id] and not found[s.id]
end

-- Where the menu says it is. The same circle every time, or a few looks would give the spot away.
local function place(s: Spot): (number, number)
    if not vague(s) then
        return s.x, s.y
    end
    local turn = (s.x * 12.9898 + s.y * 78.233) % (math.pi * 2)
    local off = set.hint * (0.2 + (s.x * 7.31 + s.y * 3.17) % 90 / 150)
    return s.x + math.cos(turn) * off, s.y + math.sin(turn) * off
end

local target: Spot? = nil
-- exact: to the real spot, also with low hints.
local function distance(s: Spot, exact: boolean?): number
    if s.nowhere then
        return math.huge
    end
    local a = s.areas
    if a ~= nil then
        -- to the edge of the closest area, which becomes the spot's place
        local best, at = math.huge, 1
        for i = 1, #a, 4 do
            local d = math.sqrt((a[i] - px) ^ 2 + (a[i + 1] - py) ^ 2) - a[i + 3]
            if d < best then
                best, at = d, i
            end
        end
        if s ~= target then
            s.x, s.y, s.z = a[at], a[at + 1], a[at + 2]
        end
        return math.max(0, best)
    end
    local x, y = s.x, s.y
    if not exact then
        x, y = place(s)
    end
    return math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
end

local COMPASS = { "E", "NE", "N", "NW", "W", "SW", "S", "SE" }
local function where(s: Spot): string
    if not has_pos or s.nowhere then
        return ""
    end
    local d = distance(s)
    if d == 0 then
        return L("here")
    elseif vague(s) then
        if d < set.hint then
            return L("around here")
        end
        d = math.floor(d / 50 + 0.5) * 50
    end
    local far = if d < 1000 then string.format("%d m", math.floor(d + 0.5)) else string.format("%.1f km", d / 1000)
    local x, y = place(s)
    local turn = math.floor(math.atan2(y - py, x - px) / (math.pi / 4) + 0.5) % 8
    return far .. " " .. L(COMPASS[turn + 1])
end

local function nearest(cat: any, exact: boolean?): Spot?
    local best, best_d = nil :: Spot?, math.huge
    for _, s in ipairs(cat.spots) do
        if not found[s.id] then
            local d = distance(s, exact)
            if d < best_d then
                best, best_d = s, d
            end
        end
    end
    return best
end

-- What the game itself has counted ---------------------------------------------------------
-- Cards and the Ocio coins: each item. The others: how many, so when a count goes up
-- beside one of our spots, that spot is the one.

local NEAR = 60 -- metres

local function ask(name: string, sig: string, ...): number?
    local ok, v = pcall(vise.native.call, "COLLECTABLE::" .. name, sig, ...)
    return if ok and type(v) == "number" then v else nil
end

local STORY = vise.joaat("story000")
local id_buf, out_buf = buffer.create(64), buffer.create(64)

local function hash(v: any): number
    return if v == nil then 0 elseif type(v) == "number" then v else vise.joaat(v)
end

local function stat(base: any, qualifier: any, owner: any): number?
    buffer.writeu32(id_buf, 0, hash(base))
    buffer.writeu32(id_buf, 4, hash(qualifier))
    buffer.writeu32(id_buf, 8, if owner == nil then STORY else hash(owner))
    buffer.fill(out_buf, 0, 0)
    local ok, got = pcall(vise.native.call, "STATS::STAT_ID_GET_FLOAT", "buf,buf->b", id_buf, out_buf)
    if not ok or got ~= true then
        return nil
    end
    local v = buffer.readf32(out_buf, 0)
    return if v == v and math.abs(v) < 1e12 then v else nil
end

-- A yes or no the game keeps for one spot. Some are stored as a count, some as a flag.
local function is_done(base: string, qualifier: number): boolean
    buffer.writeu32(id_buf, 0, vise.joaat(base))
    buffer.writeu32(id_buf, 4, qualifier)
    buffer.writeu32(id_buf, 8, STORY)
    for _, kind in ipairs({ "INT", "BOOL" }) do
        buffer.fill(out_buf, 0, 0)
        local ok, got = pcall(vise.native.call, "STATS::STAT_ID_GET_" .. kind, "buf,buf->b", id_buf, out_buf)
        if ok and got == true then
            return (if kind == "INT" then buffer.readi32(out_buf, 0) else buffer.readu8(out_buf, 0)) > 0
        end
    end
    return false
end

local function sync_keyed(cat: any)
    for _, s in ipairs(cat.spots) do
        if s.key ~= nil and not found[s.id] then
            local n = ask("_COLLECTABLE_GET_NUM_FOUND", "u32->i32", s.key)
            if n ~= nil and n > 0 then
                found[s.id] = true
            end
        end
    end
end

-- The game counted one more: it is the closest spot, if you are there.
local function one_more(cat: any, near: number)
    local s = nearest(cat, true)
    if s ~= nil and has_pos and distance(s, true) <= near then
        found[s.id] = true
        ticked[s.id] = true -- the game only says how many, not which
        save_ticks()
        log(s.id .. " ticked: the game counted one more here")
    end
end

local function sync_count(cat: any)
    local n, all = 0, 0
    for _, h in ipairs(cat.live) do
        local f = ask("_COLLECTABLE_CATEGORY_GET_NUM_FOUND", "u32,u32->i32", h, 0)
        local t = ask("_COLLECTABLE_CATEGORY_GET_COUNT", "u32,u32->i32", h, 0)
        if f == nil or t == nil or t <= 0 then
            return
        end
        n += f
        all += t
    end
    local before = cat.seen
    cat.seen, cat.total = n, all
    if before ~= nil and n == before + 1 then
        one_more(cat, NEAR)
    end
end

-- Gym memberships: only a number too, in the statistics.
by_id.gym.counter = "gymmembershipowned"
local function sync_counter(cat: any)
    local n = stat(cat.counter, nil, nil) or 0
    if cat.seen ~= nil and n == cat.seen + 1 then
        one_more(cat, 120) -- gyms are big
    end
    cat.seen = n
end

-- Jumps, flights and meditation spots: the game's own mark for each.
local function sync_done(cat: any)
    for _, s in ipairs(cat.spots) do
        if s.stat ~= nil and not found[s.id] then
            local first = is_done(cat.done, s.stat[1])
            local all = first and (s.stat[2] == nil or is_done(cat.done, s.stat[2]))
            if s.both then
                s.left = if first and not all then "Jason still has to." elseif not first and is_done(cat.done, s.stat[2]) then "Lucia still has to." else nil
            end
            if all then
                found[s.id] = true
            end
        end
    end
end

-- Labs: the game swaps a destroyed one for its burnt building.
local function sync_burnt(cat: any)
    for _, s in ipairs(cat.spots) do
        if s.burnt ~= nil and not found[s.id] then
            local ok, on = pcall(vise.native.call, "STREAMING::IS_IPL_ACTIVE_HASH", "u64->b", s.burnt)
            if ok and on == true then
                found[s.id] = true
            end
        end
    end
end

-- Just ticked by the game, with no known place: keep where the player is.
local function keep_place(s: Spot)
    s.x, s.y, s.nowhere, s.kept = px, py, nil, true
    s.cat.placed = nil
    places[s.id] = string.format("%.1f,%.1f", px, py)
    local out = {}
    for id, p in pairs(places) do
        table.insert(out, id .. "=" .. p)
    end
    table.sort(out)
    parts.keep("places", table.concat(out, "\n"))
    log(string.format("place kept: %s at %.1f %.1f", s.id, px, py))
end

-- Animals, vehicles and weapons: the game's lists of the ones studied (cat.kind).
-- Fish, special versions, deck animals: a statistic for each (cat.base).
local function sync_names(cat: any)
    for _, s in ipairs(cat.spots) do
        if not found[s.id] then
            for _, name in ipairs(s.names or {}) do
                local ok, on
                if cat.base ~= nil then
                    ok, on = true, is_done(cat.base, name)
                else
                    -- player, kind (1 animals, 3 vehicles, 5 weapons), name
                    ok, on = pcall(vise.native.call, "PLAYER::_GET_HAS_PLAYER_DISCOVERED_CHARACTER_NAME_SP", "i32,i32,u32->b", 0, cat.kind, name)
                end
                if ok and on == true then
                    found[s.id] = true
                    if s.nowhere and not cat.waiting and cat.base == "kitcollected" and has_pos then
                        keep_place(s)
                    end
                    break
                end
            end
        end
    end
end

local synced: { any } = {}
for _, cat in ipairs(cats) do
    if cat.keyed or cat.live ~= nil or cat.done ~= nil or cat.burns or cat.kind ~= nil or cat.base ~= nil or cat.counter ~= nil then
        table.insert(synced, cat)
        cat.waiting = true -- not read from the game yet
    end
end

-- One category at a time, so no frame has much to do. The kind you are after has
-- every second turn.
local sync_i, sync_turn = 0, false
local function sync_next(after: any)
    sync_turn = not sync_turn
    local cat = after
    if cat == nil or sync_turn or table.find(synced, cat) == nil then
        sync_i = sync_i % #synced + 1
        cat = synced[sync_i]
    end
    if cat.keyed then
        sync_keyed(cat)
    elseif cat.done ~= nil then
        sync_done(cat)
    elseif cat.burns then
        sync_burnt(cat)
    elseif cat.kind ~= nil or cat.base ~= nil then
        sync_names(cat)
    elseif cat.live ~= nil then
        sync_count(cat)
    elseif cat.counter ~= nil then
        sync_counter(cat)
    end
    cat.waiting = nil
    recount()
end

-- The Progress pages ------------------------------------------------------------------------
-- Every count and percentage comes from the game's own statistics (read only).

local overall: number? = nil

-- What is on the game's map (more below).
type Shade = { key: string, name: string, at: { number }, ids: { number }, cat: any, spots: { Spot }?,
    all: { boolean }?, -- a whole list: which of its spots were drawn as found
    next: number?, -- ... and the next one to draw
    view: number?, -- the view of the list it was drawn from: to find, found, all
    ahead: { Spot }?, -- a tour: its stops, for their names
    told: boolean? } -- the player knows that they did not all fit
local shades: { Shade } = {}

local function shade_index(key: string): number?
    for i, s in ipairs(shades) do
        if s.key == key then
            return i
        end
    end
    return nil
end

-- line.part: 0 to 1 for the bar. line.value: the text. line.done: nothing left to do.
local function read_line(l: any)
    if l.fixed or l.trophy ~= nil then
        return -- their modules fill these in
    end
    if l.set ~= nil then
        local c = l.set.choices[choice(l.set)]
        l.value, l.hint = c[2], c[3] or l.set.hint
        return
    end
    if l.action ~= nil then
        l.value = if l.action == "all" and shade_index("all-100") ~= nil then "On" elseif l.action == "all" then "Off" else ""
        return
    end
    local pct = if l.pct ~= nil then stat("totalprogressmade", l.pct) else nil
    local n = if l.stat ~= nil then stat(l.stat[1], l.stat[2], l.stat[3]) else nil
    local cat, of = if l.cat ~= nil then by_id[l.cat] else nil, l.of
    local real = n ~= nil or pct ~= nil -- read from the game, not a stand-in
    if l.pct == nil and l.stat == nil and cat ~= nil then
        n, of = cat.found, cat.total
        real = not cat.waiting
    elseif n == nil and pct ~= nil and of ~= nil then
        n = math.floor(pct * of / 100 + 0.5)
    elseif n == nil and l.pct == nil then
        n = 0 -- a count the game has not started yet
    end
    l.n = if real and of ~= nil and not l.money then n else nil -- for "since last time"
    local part = if pct ~= nil then pct / 100 elseif n ~= nil and of ~= nil then n / of else 0
    l.part = math.clamp(part, 0, 1)
    l.done = part >= 0.9999
    if n == nil or of == nil then
        l.value = if pct ~= nil then string.format("%.0f%%", pct) else "-"
    elseif l.money then
        l.value = if l.done then "Done" else string.format("$%dk / $%dk", math.floor(n / 1000), of / 1000)
    else
        l.value = string.format("%d/%d", math.min(n, of), of) -- the game counts on past what 100% needs
    end
end

-- The first page: what still counts for 100%, the closest to done first.
local NEXT_LINES = 12
local next_page = { name = "What Next", lines = {} :: { any } }
local pct_lines: { any } = {}
do
    local seen: { [string]: boolean } = {}
    for _, page in ipairs(PAGES) do
        for _, l in ipairs(page.lines) do
            if l.pct ~= nil and not seen[l.pct] then
                seen[l.pct] = true
                table.insert(pct_lines, l)
            end
        end
    end
    table.insert(PAGES, 1, next_page)
    for _, page in ipairs(PAGES) do
        if page.name == "Extras" then
            table.insert(page.lines, 2, { name = "Search", hint = "Find any spot by its name, or by the name of its list.", action = "search" })
        end
    end
    local lines, map = {}, {
        { name = "Everything for 100%", hint = "The 200 closest spots that still count for 100%, from every list, on the game's map.", action = "all" },
        { name = "Clear the Map", hint = "Takes every list off the game's map. Your route stays.", action = "clear" },
    }
    local on_map_page = { reach = true, say = true, shown = true, size = true, hint = true }
    for _, s in ipairs(SETTINGS) do
        table.insert(if on_map_page[s.id] then map else lines, { name = s.name, hint = s.hint, set = s })
    end
    table.insert(lines, { name = "Report a Problem", hint = "Adds what a bug report needs to the log file. Then send that file with your report.", action = "report" })
    parts.sessions = { name = "Sessions", lines = {} :: { any } }
    table.insert(PAGES, parts.trophies.page)
    table.insert(PAGES, parts.sessions)
    table.insert(PAGES, { name = "Map", lines = map })
    table.insert(PAGES, { name = "Settings", lines = lines })
end

local function sort_next()
    local a = {}
    for _, l in ipairs(pct_lines) do
        if not l.done then
            table.insert(a, l)
        end
    end
    table.sort(a, function(p: any, q: any)
        return if p.part == q.part then p.name < q.name else p.part > q.part
    end)
    table.clear(next_page.lines)
    for i = 1, math.min(NEXT_LINES, #a) do
        next_page.lines[i] = a[i]
    end
    if #a == 0 then
        next_page.lines[1] = { name = "Everything Is Done", hint = "Nothing left that counts for 100%.", part = 1, value = "" }
    end
end

local function read_pages()
    overall = stat("totalprogressmade", nil)
    for _, page in ipairs(PAGES) do
        for _, l in ipairs(page.lines) do
            read_line(l)
        end
    end
    parts.trophies.read()
    parts.session.fill(parts.sessions.lines)
end

-- Since last time ----------------------------------------------------------------------------
-- When the menu opens, what went up since it was last opened (kept between game sessions).
-- A count only counts once the game has given it.
local tracked: { { key: string, line: any } } = {}
do
    local seen: { [string]: boolean } = {}
    for _, page in ipairs(PAGES) do
        if page ~= next_page and page.name ~= "More" and page ~= parts.trophies.page and page.name ~= "Map" and page.name ~= "Settings" then
            for _, l in ipairs(page.lines) do
                local key = if l.pct ~= nil then "p:" .. l.pct elseif l.cat ~= nil and l.stat == nil then "c:" .. l.cat else "n:" .. l.name
                if l.page == nil and l.cat ~= "near" and not l.money and not seen[key] then
                    seen[key] = true
                    table.insert(tracked, { key = key, line = l })
                end
            end
        end
    end
end
local last_n: { [string]: number } = {}
local last_pct: number? = nil
do
    local saved = vise.storage.get("last")
    if type(saved) == "table" then
        last_pct = if type(saved.pct) == "number" then saved.pct else nil
        if type(saved.n) == "string" then
            for k, v in string.gmatch(saved.n, "([^=\n]+)=(%d+)") do
                last_n[k] = tonumber(v) :: number
            end
        end
    end
end

-- Sessions and trophies: what they need from here. A session counts the lists of the More page too.
parts.counted = table.clone(tracked)
do
    local lines: { [string]: any } = {}
    for _, page in ipairs(PAGES) do
        if page.name == "More" then
            for _, l in ipairs(page.lines) do
                table.insert(parts.counted, { key = "c:" .. l.cat, line = l })
            end
        end
    end
    for _, t in ipairs(parts.counted) do
        lines[t.key] = t.line
    end
    parts.session.use({ L = L, F = F, log = log, now = parts.box.now, keep = parts.keep, tracked = lines })
    parts.trophies.use({ stat = stat, found = found, cards = by_id.card.spots, overall = function()
        return overall
    end })
end
-- Every 5 seconds. The session starts when every list was read from the game once: what that finds is not new.
parts.time = 0
function parts.keep_session()
    if not has_pos or overall == nil then
        parts.time = 0 -- no game loaded: nothing is played
        return
    end
    for _, cat in ipairs(synced) do
        if cat.waiting then
            return
        end
    end
    local counts = {}
    for _, t in ipairs(parts.counted) do
        counts[t.key] = t.line.n
    end
    parts.session.look(parts.time, overall, parts.all_found, counts)
    parts.time = 0
end

local news, news_age = "", 0 -- shown at the foot of the menu for a while after it opens

local function since_last()
    if not has_pos then
        return -- no game to compare yet
    end
    local first = next(last_n) == nil
    local ups: { { by: number, name: string } } = {}
    for _, t in ipairs(tracked) do
        local n = t.line.n
        if n ~= nil then
            local was = last_n[t.key]
            if was ~= nil and n > was then
                table.insert(ups, { by = n - was, name = t.line.name })
            end
            last_n[t.key] = n
        end
    end
    table.sort(ups, function(a, b)
        return if a.by == b.by then a.name < b.name else a.by > b.by
    end)
    local all = {}
    for i = 1, math.min(2, #ups) do -- every letter is one of the 360 pieces of a frame, and the rows need them
        table.insert(all, "+" .. ups[i].by .. " " .. L(ups[i].name))
    end
    if #ups > 2 then
        table.insert(all, F("and %d more", #ups - 2))
    end
    local text = table.concat(all, ", ")
    local now = overall
    if now ~= nil and now > 0 then
        if last_pct ~= nil and now >= last_pct + 0.05 then
            text ..= (if text ~= "" then ". " else "") .. string.format("%.1f%% %s %.1f%%", last_pct, LOOK.arrow, now)
        end
        last_pct = now
    end
    local out = {}
    for k, v in pairs(last_n) do
        table.insert(out, k .. "=" .. v)
    end
    table.sort(out)
    parts.keep("last", { pct = last_pct, n = table.concat(out, "\n") })
    if text ~= "" and not first then
        news, news_age = F("Since last time: %s", text) .. ".", 0
        log("since last time: " .. text)
    end
end

-- Shaded areas on the game's map ------------------------------------------------------------

local MOST_AREAS = 600 -- on the map at once; the oldest go first
local PER_TICK = 16 -- a whole list is drawn and taken away a few at a time
local leaving: { number } = {} -- circles of whole lists on their way off the map

local function wipe(s: Shade)
    for _, id in ipairs(s.ids) do
        if s.all ~= nil then
            table.insert(leaving, id)
        else
            PINS.remove(id)
        end
    end
    table.clear(s.ids)
end

-- One pin: the icon of its list, with the name of what is there.
local function pin(cat: any, name: string, on: boolean, x: number, y: number, z: number, r: number): number?
    return PINS.add(cat.id, if on then name .. " (" .. L("Found") .. ")" else name, on, x, y, z, r)
end

local function paint(s: Shade)
    if s.all ~= nil then
        s.next = 1 -- paint_more does it
        return
    end
    for i = 1, #s.at, 4 do
        local p = ((s.ahead or s.spots or {}) :: any)[(i + 3) // 4]
        local id = pin(s.cat, if p ~= nil then p.name else s.name, false, s.at[i], s.at[i + 1], s.at[i + 2], s.at[i + 3])
        if id ~= nil then
            table.insert(s.ids, id)
        end
    end
end

-- One spot of a whole list, grey when it is found. False when the game takes no more.
local function paint_spot(s: Shade, i: number): boolean
    local p = (s.spots :: any)[i] :: Spot
    local x, y = place(p)
    local on = found[p.id] == true
    local id = pin(p.cat, p.name, on, x, y, p.z, if vague(p) then set.hint else set.size)
    if id == nil then
        return false
    end
    s.ids[i] = id;
    (s.all :: any)[i] = on
    return true
end

-- Every tick: the next few circles of whole lists.
local function paint_more()
    for _ = 1, math.min(PER_TICK, #leaving) do
        PINS.remove(table.remove(leaving) :: number)
    end
    for _, s in ipairs(shades) do
        if s.next ~= nil then
            local n = #(s.spots :: any)
            for _ = 1, PER_TICK do
                local i = s.next :: number
                local p = (s.spots :: any)[i]
                if p ~= nil and not PINS.ready(p.cat.id, found[p.id] == true) then
                    return -- its icon is made in a later tick
                end
                if i > n or not paint_spot(s, i) then
                    s.next = nil
                    local grey = 0
                    for _, on in ipairs(s.all :: any) do
                        grey += if on then 1 else 0
                    end
                    log(string.format("%s: the whole list, %d of %d on the map, %d found", s.key, #s.ids, n, grey))
                    if #s.ids < n and not s.told then
                        s.told = true
                        UI.notify(F("The game's map only took %d of %d.", #s.ids, n), { title = L(s.name) })
                    end
                    break
                end
                s.next = i + 1
            end
            return
        end
    end
end

local function unshade(key: string): boolean
    local i = shade_index(key)
    if i == nil then
        return false
    end
    wipe(shades[i])
    table.remove(shades, i)
    log(key .. ": off the map")
    return true
end

local function shade(key: string, name: string, at: { number }, cat: any, spots: { Spot }?, all: boolean?, ahead: { Spot }?): Shade?
    -- What a setting draws again keeps its place in the row, and what comes back from last time counts as the oldest.
    local i = if parts.in_place then shade_index(key) or 1 else nil
    unshade(key)
    local s: Shade = { key = key, name = name, at = at, ids = {}, cat = cat, spots = spots, all = if all then {} else nil, ahead = ahead }
    local n = #at / 4
    for _, o in ipairs(shades) do
        n += #o.at / 4
    end
    while n > MOST_AREAS and #shades > 0 do
        if i == 1 then -- all the others are newer
            log(key .. ": no room on the map")
            return nil
        end
        n -= #shades[1].at / 4
        unshade(shades[1].key)
        i = if i ~= nil then i - 1 else nil
    end
    if all then
        log(string.format("%s: going on the map, %d", key, #at / 4))
    end
    PINS.again()
    paint(s)
    table.insert(shades, i or #shades + 1, s)
    if not all then
        log(string.format("%s: %d of %d areas on the map", key, #s.ids, #at / 4))
    end
    return s
end

-- Destination -----------------------------------------------------------------------------
-- The game's own destination marker: its pin on the map and its route on the radar.

local target_age = 0
local target_x, target_y = 0, 0 -- where its pin is
local here: Spot? = nil -- the spot we sent the player to, until the game counts it

-- A tour: the closest spots of a list, one after the other.
type Tour = { cat: any, stops: { Spot }, i: number, there: boolean }
local tour: Tour? = nil

local function at_target(): boolean
    local d = GameUI.map.destination.get()
    return d ~= nil and math.abs(d.x - target_x) < 5 and math.abs(d.y - target_y) < 5
end

-- Low hints: the circle around the destination stays after you arrive, until the spot is found.
local function looked_for(): Spot?
    local i = shade_index("look")
    return if i ~= nil then (shades[i].spots :: any)[1] else nil
end

local function going(s: Spot?): boolean
    return s ~= nil and (target == s or looked_for() == s)
end

local function clear_target()
    local s = target
    target = nil
    -- a destination the player has set since then is theirs: leave it
    if s ~= nil and at_target() then
        GameUI.map.destination.clear()
        log("destination cleared")
    end
end

local function drop_target()
    clear_target()
    unshade("look")
end

local function set_target(s: Spot)
    local x, y = place(s)
    local ok, why = GameUI.map.destination.set_coords({ x = x, y = y, z = s.z })
    if not ok then
        log("no destination: " .. tostring(why))
        UI.notify(L("The game did not take the destination."), { title = "CompletionistVI" })
        return
    end
    target, target_age, here = s, 0, s
    target_x, target_y = x, y
    if vague(s) and tour == nil then
        shade("look", s.name, { x, y, s.z, set.hint }, s.cat, { s })
    else
        unshade("look")
    end
    log(string.format("destination %s (%.1f, %.1f)", s.id, x, y))
end

-- The game has counted the spot the player was sent to: on to the next one.
local function go_on()
    local s = here
    if s == nil or not found[s.id] then
        return
    end
    here = nil
    local was = target
    if was ~= nil and was ~= s then
        return
    end
    drop_target()
    local n = if set.go_on and tour == nil then nearest(s.cat) else nil
    if n ~= nil and GameUI.map.destination.get() == nil then
        set_target(n)
        UI.notify(F("Next: %s, %s.", n.name, where(n)), { title = F("%s done", s.name) })
    end
end

-- Every found spot of a list, or all of them: those still to find first, in case the game's map gets full.
local function shade_all(cat: any, view: number)
    local key = "list-" .. cat.id
    local spots: { Spot }, at, done = {}, {}, 0
    for _, want in ipairs({ false, true }) do
        for _, s in ipairs(cat.spots) do
            if not s.nowhere and (found[s.id] == true) == want and (want or view == 3) then
                table.insert(spots, s)
                done += if want then 1 else 0
                for _, v in ipairs({ s.x, s.y, s.z, set.size }) do
                    table.insert(at, v)
                end
            end
        end
    end
    if #spots == 0 then
        unshade(key)
        UI.notify(L("Nothing here yet."), { title = L(cat.name) })
        return
    end
    local i = shade_index(key)
    local again = i ~= nil and shades[i].view == view
    local on = shade(key, cat.name, at, cat, spots, true)
    if on == nil then
        return
    end
    on.view = view
    if not again and view == 3 then
        UI.notify(F(if PINS.has_icons(cat.id) then "%d of %d found. The found ones are grey." else "%d of %d found. The found ones are small and faded.", done, #spots), { title = L(cat.name) })
    end
end

-- A list on the map, as its view shows it: the closest ones still to find (1), the found ones (2) or all (3).
local function shade_list(cat: any, view: number)
    if view ~= 1 then
        shade_all(cat, view)
        return
    end
    local left: { Spot } = {}
    for _, s in ipairs(cat.spots) do
        if not found[s.id] and not s.nowhere then
            s.dist = distance(s)
            table.insert(left, s)
        end
    end
    table.sort(left, function(a: Spot, b: Spot)
        return if a.dist == b.dist then a.id < b.id else a.dist < b.dist
    end)
    local at, spots = {}, {}
    for i = 1, math.min(set.shown, #left) do
        local s = left[i]
        table.insert(spots, s)
        local x, y = place(s)
        for _, v in ipairs({ x, y, s.z, if vague(s) then set.hint else set.size }) do
            table.insert(at, v)
        end
    end
    if #at > 0 then
        local on = shade("list-" .. cat.id, cat.name, at, cat, spots)
        if on ~= nil then
            on.view = 1
        end
    else
        unshade("list-" .. cat.id)
    end
end

-- Everything that still counts for 100%: the closest spots of all those lists together.
local ALL, ALL_MOST, ALL_MOVED = "all-100", 200, 1500
local all_x, all_y, all_fit = 0, 0, false -- where the player was; every one is on the map
local ALSO = { totalstunts = { "jump", "base", "bridge", "knife" }, booksandmagazines = { "book" } } -- lists on other pages
-- The lists that still count for 100%.
function parts.still_counting(): { any }
    local cats: { any }, seen: { [string]: boolean } = {}, {}
    local function take(id: string?)
        local cat = by_id[id or ""]
        if cat ~= nil and not cat.areas and not seen[cat.id] then
            seen[cat.id] = true
            table.insert(cats, cat)
        end
    end
    for _, l in ipairs(pct_lines) do
        if not l.done then
            take(l.cat)
            for _, id in ipairs((ALSO :: any)[l.pct] or {}) do
                take(id)
            end
        end
    end
    return cats
end
local function shade_everything()
    read_player()
    local cats: { any } = parts.still_counting()
    -- Sorting thousands takes more steps than VISE allows in a tick: count them by distance, then sort the close ones.
    local all: { Spot }, rings: { number } = {}, {}
    for _, cat in ipairs(cats) do
        for _, s in ipairs(cat.spots) do
            if not found[s.id] and not s.nowhere then
                local dx, dy = s.x - px, s.y - py
                s.dist = math.sqrt(dx * dx + dy * dy)
                local ring = math.min(s.dist // 100, 400) + 1
                rings[ring] = (rings[ring] or 0) + 1
                table.insert(all, s)
            end
        end
    end
    local sum, last = 0, 0
    while sum < math.min(ALL_MOST, #all) do
        last += 1
        sum += rings[last] or 0
    end
    local left: { Spot } = {}
    for _, s in ipairs(all) do
        if s.dist // 100 + 1 <= last or last > 400 then
            table.insert(left, s)
        end
    end
    table.sort(left, function(a: Spot, b: Spot)
        return if a.dist == b.dist then a.id < b.id else a.dist < b.dist
    end)
    local at, spots = {}, {}
    for i = 1, math.min(ALL_MOST, #left) do
        spots[i] = left[i]
        for _, v in ipairs({ left[i].x, left[i].y, left[i].z, set.size }) do
            table.insert(at, v)
        end
    end
    all_x, all_y, all_fit = px, py, #all <= ALL_MOST
    if #spots > 0 then
        shade(ALL, "Everything for 100%", at, spots[1].cat, spots, true)
    else
        unshade(ALL)
        UI.notify(L("All found."), { title = L("Everything for 100%") })
    end
end

local function clear_map()
    for _, s in ipairs(table.clone(shades)) do
        if s.key ~= "look" and s.key ~= "tour" then
            unshade(s.key)
        end
    end
end

-- Whole lists are drawn one a tick: VISE only frees memory between ticks, and stops a script that takes too much in one.
parts.jobs = {} :: { () -> () }
function parts.work()
    if #parts.jobs > 0 and (PINS.api.direct() or not PINS.full()) then
        table.remove(parts.jobs, 1)()
    end
end

-- The lists on the map are kept for the next time the game starts.
local bring_back = 4 -- looks, 5 seconds apart, until those of last time are put back: the game's own counts come in first
parts.last_time = {} :: { string } -- the ones still to be put back, the oldest first
do
    local saved = vise.storage.get("on_map")
    for line in string.gmatch(if type(saved) == "string" then saved else "", "[^\n]+") do
        table.insert(parts.last_time, line)
    end
end
local function remember(off: string?) -- off: the list that was just switched
    local out: { string } = {}
    for _, line in ipairs(parts.last_time) do
        if line ~= ALL and (string.match(line, "^(%a+):") or line) ~= off then -- a list takes ALL off the map, also before it is back
            table.insert(out, line)
        end
    end
    parts.last_time = table.clone(out)
    for _, s in ipairs(shades) do
        if s.key == ALL then
            table.insert(out, ALL)
        elseif string.sub(s.key, 1, 5) == "list-" then
            table.insert(out, s.cat.id .. ":" .. (s.view or 1))
        end
    end
    parts.keep("on_map", table.concat(out, "\n"))
end

local function bring_lists_back()
    if bring_back < 1 or not has_pos then
        return
    end
    bring_back -= 1
    if bring_back > 0 then
        return
    end
    for _ = 1, #parts.last_time do
        table.insert(parts.jobs, function() -- the newest first, so that the oldest are the ones that do not fit
            local line = table.remove(parts.last_time) or ""
            local id, view = string.match(line, "^(%a+):([123])$")
            local cat = by_id[id or ""]
            parts.in_place = true
            if line == ALL and shade_index(ALL) == nil then
                shade_everything()
            elseif cat ~= nil and not cat.areas and shade_index("list-" .. cat.id) == nil then
                shade_list(cat, tonumber(view) :: number)
            end
            parts.in_place = false
        end)
    end
end

-- Draws again what the settings change: all of them, or the one with this spot. The newest first: they may take more room now,
-- and it is the oldest that have to go.
local function shade_again(only: Spot?)
    for at = #shades, 1, -1 do
        local key, cat = shades[at].key, shades[at].cat
        if key == ALL or (string.sub(key, 1, 5) == "list-" and (only == nil or only.cat == cat)) then
            table.insert(parts.jobs, function()
                local i = shade_index(key) -- it may be off the map by now
                parts.in_place = true
                if i ~= nil and key == ALL then
                    shade_everything()
                elseif i ~= nil then
                    shade_list(cat, shades[i].view or 1)
                end
                parts.in_place = false
            end)
        end
    end
end

-- Loading a save takes our areas away: put them back. Found spots lose theirs.
local function keep_shades()
    for _, s in ipairs(table.clone(shades)) do
        local redo = false
        for i, p in ipairs(s.spots or {}) do
            local all = s.all
            if all == nil then
                redo = redo or found[p.id] == true
            elseif s.ids[i] ~= nil and all[i] ~= (found[p.id] == true) then -- found, or not after all: its other icon
                local old = s.ids[i]
                if paint_spot(s, i) then
                    table.insert(leaving, old)
                    log(string.format("%s: %s drawn again, found: %s", s.key, p.id, tostring(all[i])))
                end
            end
        end
        if redo and s.key == "look" then
            unshade("look")
        elseif redo then
            shade_list(s.cat, s.view or 1)
        elseif s.key == ALL and not all_fit and math.abs(px - all_x) + math.abs(py - all_y) > ALL_MOVED then
            shade_everything()
        elseif s.ids[1] ~= nil then
            local ok, x, y = pcall(vise.native.call, "MAP::GET_BLIP_COORDS", "i32->v3", s.ids[1])
            if ok and x == 0 and y == 0 then
                wipe(s)
                paint(s)
            end
        elseif s.next == nil then
            paint(s)
        end
    end
end

-- Tours -----------------------------------------------------------------------------------

local LEFT_BEHIND = 60 -- metres from a stop, after reaching it: on to the next one

local function left_behind(s: Spot): number
    return LEFT_BEHIND + (if vague(s) then set.hint else 0)
end

local function end_tour()
    tour = nil
    unshade("tour")
end

local function tour_length(a: { Spot }): number
    local n, x, y = 0, px, py
    for _, s in ipairs(a) do
        local sx, sy = place(s)
        n += math.sqrt((sx - x) ^ 2 + (sy - y) ^ 2)
        x, y = sx, sy
    end
    return n
end

-- The closest spots, in an order without needless back and forth: always the next
-- closest, then any stretch that is shorter the other way round is turned.
local function plan_tour(cat: any): { Spot }
    local left: { Spot } = {}
    for _, s in ipairs(cat.spots) do
        if not found[s.id] and not s.nowhere then
            s.dist = distance(s)
            table.insert(left, s)
        end
    end
    table.sort(left, function(a: Spot, b: Spot)
        return if a.dist == b.dist then a.id < b.id else a.dist < b.dist
    end)
    for i = #left, set.tour + 1, -1 do
        left[i] = nil
    end
    local stops: { Spot } = {}
    local x, y = px, py
    while #left > 0 do
        local best, at = math.huge, 1
        for i, s in ipairs(left) do
            local sx, sy = place(s)
            local d = (sx - x) ^ 2 + (sy - y) ^ 2
            if d < best then
                best, at = d, i
            end
        end
        local s = table.remove(left, at) :: Spot
        table.insert(stops, s)
        x, y = place(s)
    end
    local better = true
    while better do
        better = false
        for i = 1, #stops - 1 do
            for j = i + 1, #stops do
                local try = table.clone(stops)
                for k = 0, j - i do
                    try[i + k] = stops[j - k]
                end
                if tour_length(try) < tour_length(stops) - 1 then
                    stops = try
                    better = true
                end
            end
        end
    end
    return stops
end

local function go_to_stop()
    local t = tour
    if t == nil then
        return
    end
    while t.stops[t.i] ~= nil and found[t.stops[t.i].id] do
        t.i += 1
    end
    local s = t.stops[t.i]
    if s == nil then
        UI.notify(L("That was the last stop."), { title = L(t.cat.name) })
        log("tour finished")
        end_tour()
        return
    end
    t.there = false
    local at, ahead = {}, {}
    for i = t.i, #t.stops do
        local p = t.stops[i]
        table.insert(ahead, p)
        local x, y = place(p)
        for _, v in ipairs({ x, y, p.z, if vague(p) then set.hint else set.size }) do
            table.insert(at, v)
        end
    end
    shade("tour", t.cat.name, at, t.cat, nil, nil, ahead)
    set_target(s)
    if target ~= s then
        end_tour()
        return
    end
    UI.notify(F("Stop %d of %d: %s", t.i, #t.stops, s.name), { title = L(t.cat.name) })
end

local function start_tour(cat: any)
    local stops = plan_tour(cat)
    if #stops == 0 then
        UI.notify(L("Nothing here has a place to go to."), { title = L(cat.name) })
        return
    end
    tour = { cat = cat, stops = stops, i = 1, there = false }
    log(string.format("tour of %s: %d stops, %.1f km", cat.id, #stops, tour_length(stops) / 1000))
    go_to_stop()
end

local function follow_tour()
    local t = tour
    if t == nil then
        return
    end
    local s = t.stops[t.i]
    if found[s.id] then
        if target == s then
            clear_target()
        end
        go_to_stop()
    elseif t.there then
        if has_pos and distance(s) > left_behind(s) then
            t.i += 1
            go_to_stop()
        end
    elseif target ~= s then
        log("tour left") -- the player chose something else
        end_tour()
    end
end

-- The hint area has changed, or one spot (s) was shown or hidden again: everything on the map follows.
local function hints_changed(s: Spot?)
    shade_again(s)
    local t = tour
    if t ~= nil then
        if s == nil or t.stops[t.i] == s then
            go_to_stop()
        end
        return
    end
    local now = target or looked_for()
    if now ~= nil and (s == nil or s == now) then
        set_target(now)
    end
end

local told: { [string]: boolean } = {} -- spots the player got a message about

-- The shortcut to the closest spot -----------------------------------------------------------
-- Of the lists on the map; with none there, of everything that still counts for 100%. Pressed again: the next closest.

parts.passed = {} :: { [string]: boolean } -- the ones the player did not want
parts.sent = nil :: Spot? -- where the shortcut sent the player last
function parts.go_closest()
    read_player()
    if not has_pos then
        return
    end
    local passed = parts.passed
    local sent: Spot? = parts.sent
    if sent ~= nil and (target == sent or (target == nil and distance(sent) < left_behind(sent))) then -- on the way, or there already
        passed[sent.id] = true
    else
        table.clear(passed)
    end
    local from: { any } = {}
    for _, s in ipairs(shades) do
        if string.sub(s.key, 1, 5) == "list-" and s.view ~= 2 then
            table.insert(from, s.cat)
        end
    end
    local listed = #from > 0
    if not listed then
        from = parts.still_counting()
    end
    local best: Spot? = nil
    for _ = 1, 2 do
        local best_d = math.huge
        best = nil
        for _, cat in ipairs(from) do
            for _, s in ipairs(cat.spots) do
                local dx, dy = s.x - px, s.y - py
                local d = dx * dx + dy * dy
                if d < best_d and not found[s.id] and not s.nowhere and not passed[s.id] then
                    best, best_d = s, d
                end
            end
        end
        if best == nil or best ~= target then
            break
        end
        passed[best.id] = true -- a tour or the menu leads there already: the next one
    end
    if best == nil then
        local again = next(passed) ~= nil
        table.clear(passed)
        parts.sent = nil
        UI.notify(L(if again then "That was the last one. Press again to start over." else "All found."),
            { title = if listed and #from == 1 then L(from[1].name) else "CompletionistVI" })
        return
    end
    if tour ~= nil then
        end_tour()
    end
    set_target(best)
    if target == best then
        parts.sent = best
        told[best.id] = true -- no "nearby" message for it as well
        UI.notify(best.name .. ", " .. where(best), { title = L(best.cat.name) })
        log("closest: " .. best.id)
    end
end

-- Minimap ---------------------------------------------------------------------------------
-- The closest collectibles still to find, as small pins that follow the player, and a message about each.

local NEAR_CATS = { "waink", "card", "doubloon", "ocio", "watch", "playlist", "style", "book", "flamingo", "underwater", "tag", "mural", "art", "kirk", "wyman" }
local MINI_MOST = 20 -- pins at once
local SAY_PAUSE = 15 -- seconds between two messages
local say_age = 0
local mini: { [string]: { id: number, x: number, y: number, z: number } } = {} -- by spot
local mini_best: { Spot } = {} -- what is on the minimap, the closest first
local mini_wait, mini_n = 0, -1

local function near_say(menu_open: boolean)
    say_age += 1 -- called twice a second
    if not set.say or menu_open or not has_pos or say_age < SAY_PAUSE * 2 then
        return
    end
    for _, s in ipairs(mini_best) do
        if not told[s.id] and not found[s.id] and s ~= target then
            told[s.id] = true
            say_age = 0
            UI.notify(if vague(s) then F("%s is close. Look around.", s.name) else s.name .. ", " .. where(s), { title = L(s.cat.name) })
            log("nearby: " .. s.id)
            return
        end
    end
end

local function mini_clear()
    for _, p in pairs(mini) do
        PINS.remove(p.id)
    end
    table.clear(mini)
    table.clear(mini_best)
end

-- What they are picked from: the lists that are on the map, as these pins show there too. With none, every kind.
local function mini_from(): { { Spot } }
    local out = {}
    for _, s in ipairs(shades) do
        if s.key == ALL then
            table.insert(out, s.spots or {})
        elseif string.sub(s.key, 1, 5) == "list-" and s.view ~= 2 then
            table.insert(out, s.cat.spots)
        end
    end
    if #out == 0 then
        for _, id in ipairs(NEAR_CATS) do
            if by_id[id] ~= nil then
                table.insert(out, by_id[id].spots)
            end
        end
    end
    return out
end

local function mini_tick() -- twice a second; works on every fourth
    mini_wait += 1
    if mini_wait < 4 then
        return
    end
    mini_wait = 0
    local most = MINI_MOST
    if set.reach == 0 or not has_pos then
        if next(mini) ~= nil then
            mini_clear()
            log("minimap: off")
        end
        mini_n = -1
        return
    end
    -- the closest ones, in order
    local reach = set.reach * set.reach
    local best: { Spot }, far = {}, {} :: { number }
    for _, from in ipairs(mini_from()) do
        for _, s in ipairs(from) do
            local dx, dy = s.x - px, s.y - py
            local d = dx * dx + dy * dy
            local n = #best
            if d <= reach and (n < most or d < far[n]) and not found[s.id] and not s.nowhere and table.find(best, s) == nil then
                local i = n + 1
                while i > 1 and far[i - 1] > d do
                    i -= 1
                end
                table.insert(best, i, s)
                table.insert(far, i, d)
                best[most + 1], far[most + 1] = nil, nil
            end
        end
    end
    mini_best = best
    local keep: { [string]: boolean } = {}
    for _, s in ipairs(best) do
        local x, y = place(s)
        local was = mini[s.id]
        keep[s.id] = true
        if was ~= nil and (was.x ~= x or was.y ~= y or PINS.gone(was.id)) then -- shown exactly now, or a save was loaded
            PINS.remove(was.id)
            mini[s.id], was = nil, nil
        end
        if was == nil and not PINS.ready(s.cat.id, false) then
            mini_wait = 4 -- its icon is made the next time, half a second from now
        elseif was == nil then
            local id = pin(s.cat, s.name, false, x, y, s.z, if vague(s) then set.hint else 1)
            if id ~= nil then
                PINS.far(id)
                mini[s.id] = { id = id, x = x, y = y, z = s.z }
            end
        end
    end
    for id, p in pairs(mini) do
        if not keep[id] then
            PINS.remove(p.id)
            mini[id] = nil
        end
    end
    if mini_n ~= set.reach then
        mini_n = set.reach
        log(string.format("minimap: within %d m, %d close", mini_n, #best))
    end
end

-- The menu -------------------------------------------------------------------------------

local X, Y, W = 48, 44, 640
local ROW_H = 54
local HEAD_H = 150
local ROWS = 10 -- at once; longer pages and lists scroll
local H = HEAD_H + ROW_H * ROWS + 140
local PAD = 28
local ENOUGH = 355 -- pieces, of the 360 that fit in a frame: past this, bars and marks are left out

local C = LOOK.colours
-- The icon of each page, and of the lines that are not a list.
local PAGE_ICONS = { ["What Next"] = "nextup", ["Story & Tasks"] = "story", Exploration = "explore", Activities = "activities", Discovery = "discover",
    Stunts = "stunts", Extras = "extras", More = "more", Trophies = "trophy", Sessions = "clock", Map = "map", Settings = "gear" }

-- PS5 has no game notices for us, so the messages are drawn here: one at a time, under the money. They wait while the
-- menu is open, because the game shows only so many pieces in a frame.
local screen: any = { is_open = false }
if PS5 then
    local waiting: { { title: string, body: string, age: number, time: number } } = {}
    UI.hooks.notice = function(_kind: string, title: string, body: string): (any, any)
        if #waiting >= 4 then
            table.remove(waiting, 2) -- the newest ones matter
        end
        table.insert(waiting, { title = title, body = body, age = 0, time = 4 + #body / 15 })
        return true
    end
    UI.hud(function(dt: number)
        local m = waiting[1]
        if m == nil or screen.is_open then
            return
        end
        m.age += dt
        if m.age >= m.time then
            table.remove(waiting, 1)
            return
        end
        local w = 440
        local _, h = Draw.text(m.body, 0, 0, { size = 24, wrap = w - 48, measure = true })
        local top = if m.title ~= "" then 48 else 16
        local x, y = Draw.width() - w - 48, 150
        Draw.set_alpha(math.clamp(math.min(m.age, m.time - m.age) / 0.25, 0, 1))
        LOOK.pill(x, y, w, top + h + 16, C.panel)
        if m.title ~= "" then
            Draw.text(m.title, x + 26, y + 14, { size = 22, color = C.accent, face = "bold", max_width = w - 48 })
        end
        Draw.text(m.body, x + 26, y + top, { size = 24, color = C.text, wrap = w - 48 })
        Draw.set_alpha(1)
    end)
end
local DPAD = { left = "Left:", right = "right" } -- arrow keys, or the D-pad
local FILTERS = { "To find", "Found", "All" }

-- A list folds out under its line, one at a time: open_cat is the list, parts.open_line its line, and parts.at where the
-- player is: "line", "sort" or "show" (the rows on top of the list: its order and its view) or "spot". line_i is then still its line.
-- parts.how: the order of the list, parts.sorts: the ones it can have, parts.tops: how many rows are on top of it.
local open_cat: any = nil
parts.at = "line"
parts.fold_age = 0
parts.how, parts.sorts, parts.tops = "near", {}, 1
local filter = 1
local page_i, line_i, spot_i, top_row = 1, 1, 1, 1
local list: { Spot } = {}
local age = 0
local page_top = 1 -- where the page was before a list was opened
local near_line: any, near_text = nil, "" -- the closest spot of the line picked

local function build_list()
    table.clear(list)
    local rank = open_cat.rank -- a search: how well each one matches
    if rank ~= nil then
        parts.search.count()
    end
    for _, s in ipairs(open_cat.spots) do
        local got = found[s.id] == true
        if filter == 3 or got == (filter == 2) then
            s.dist = if rank ~= nil then math.min(distance(s), 9e6) + (rank[s.id] or 0) * 1e7 else distance(s)
            table.insert(list, s)
        end
    end
    table.sort(list, function(a: Spot, b: Spot)
        return if a.dist == b.dist then a.name < b.name else a.dist < b.dist
    end)
    if open_cat == near_cat then
        for i = #list, CLOSEST + 1, -1 do
            list[i] = nil
        end
    end
    parts.sorts = parts.sort.choices(open_cat)
    parts.how = if table.find(parts.sorts, set.sort) ~= nil then set.sort else parts.sorts[1]
    parts.tops = if #parts.sorts > 1 then 2 else 1
    parts.sort.list(list, open_cat, parts.how, L)
    spot_i = math.clamp(spot_i, 1, math.max(1, #list))
end

-- The page as rows: its lines, with the open list after its own line. Where that line is, and how many rows the list has.
function parts.fold(): (number, number)
    local i = if open_cat ~= nil then table.find(PAGES[page_i].lines, parts.open_line) else nil
    return i or 0, if i ~= nil then parts.tops + math.max(1, #list) else 0
end

-- The row the player is on.
function parts.row(): number
    local fold, n = parts.fold()
    if parts.at == "sort" then
        return fold + 1
    elseif parts.at == "show" then
        return fold + parts.tops
    elseif parts.at == "spot" then
        return fold + parts.tops + spot_i
    end
    return if fold > 0 and line_i > fold then line_i + n else line_i
end

function parts.go_to(row: number)
    local fold, n = parts.fold()
    if fold == 0 or row <= fold then
        parts.at, line_i = "line", row
    elseif row > fold + n then
        parts.at, line_i = "line", row - n
    else
        line_i = fold
        local k = row - fold - parts.tops
        parts.at = if k > 0 then "spot" elseif k == 0 then "show" else "sort"
        spot_i = math.max(1, k)
    end
end

local function keep_in_view()
    local fold, n = parts.fold()
    local i, all = parts.row(), #PAGES[page_i].lines + n
    -- the line of a long list stays on top of it, so a row less is seen there
    top_row = math.clamp(top_row, math.max(1, i - ROWS + 1), if parts.at == "line" then i else math.max(1, i - 1))
    top_row = math.clamp(top_row, 1, math.max(1, all - ROWS + 1))
end

function parts.fold_in()
    if open_cat == nil then
        return
    end
    if open_cat == parts.search.cat then
        filter = parts.filter
    end
    if parts.at ~= "line" then
        top_row = page_top
    end
    open_cat, parts.open_line, parts.at = nil, nil, "line"
    keep_in_view()
end

function parts.fold_out(cat: any, line: any)
    parts.fold_in()
    page_top = top_row
    open_cat, parts.open_line, parts.at, parts.fold_age = cat, line, "spot", 0
    spot_i = 1
    build_list()
    local fold, n = parts.fold()
    top_row = math.max(top_row, fold + math.min(n, 8) + 1 - ROWS) -- more than its first row can be seen
    keep_in_view()
end

-- The lines of the page in the order that was picked. What Next has its own, and the last pages have no lists.
function parts.order_page()
    local page = PAGES[page_i]
    if page == next_page then
        sort_next()
    elseif page.name ~= "Sessions" and page.name ~= "Map" and page.name ~= "Settings" then
        parts.sort.page(page, set.order, L)
    end
end

-- To another page.
function parts.turn(to: number)
    parts.fold_in()
    page_i, line_i, top_row = (to - 1) % #PAGES + 1, 1, 1
    parts.order_page()
end

function screen._opened(self: any)
    self.is_open = true
    age = 0
    read_player()
    read_pages()
    if open_cat == nil then
        local line = PAGES[page_i].lines[line_i]
        parts.order_page()
        line_i = if PAGES[page_i] == next_page then line_i else table.find(PAGES[page_i].lines, line) or line_i
    else
        build_list()
        if parts.fold() == 0 then
            parts.fold_in()
        end
    end
    line_i = math.min(line_i, #PAGES[page_i].lines)
    keep_in_view()
end

function screen._closed(self: any)
    parts.search.wanted = false
    self.is_open = false
end

local function step(i: number, n: number): number
    if n == 0 then
        return 1
    elseif Input.pressed("down") then
        return i % n + 1
    elseif Input.pressed("up") then
        return (i - 2) % n + 1
    end
    return i
end

local function go_nearest(cat: any)
    local s = nearest(cat)
    if s ~= nil then
        set_target(s)
    end
end

-- Report a problem: what a bug report needs, written to the log.
local function report()
    local mine = 0
    for _ in pairs(ticked) do
        mine += 1
    end
    local waiting = 0
    for _, c in ipairs(synced) do
        waiting += if c.waiting then 1 else 0
    end
    local parts = {}
    for _, s in ipairs(SETTINGS) do
        table.insert(parts, s.id .. "=" .. tostring(set[s.id]))
    end
    log(string.format("report: CompletionistVI %s on %s, text from the %s font, natives %s", VERSION, if PS5 then "PS5" else "PC",
        Draw.font_source(), tostring(vise.native.available())))
    log("report: settings " .. table.concat(parts, " ") .. " sort=" .. set.sort)
    log(string.format("report: %s%% done, %d of %d spots found, %d ticked by hand, %d of %d lists read, position %s",
        if overall ~= nil then string.format("%.1f", overall) else "?", near_cat.found, near_cat.total, mine, #synced - waiting, #synced,
        if has_pos then string.format("%.0f %.0f", px, py) else "unknown"))
    log(string.format("report: destination %s, tour %s, %d areas on the map", if target ~= nil then target.id else "none",
        if tour ~= nil then tour.cat.id else "none", #shades))
    UI.notify(L(if PS5 then "Details were added to /data/completionist/log.txt. Send that file with your report."
        else "Details were added to vise.log in your game folder. Send that file with your report."), { title = "CompletionistVI" })
end

-- Ticks from your other copy of the mod (PC <-> PS5). On PS5 the loader puts them in "import";
-- on PC the small completionist_import.luau script sends them.
local brought, brought_told = 0, true
local function take_ticks(text: any): number
    local n = 0
    if type(text) == "string" then
        for id in string.gmatch(text, "[^\n]+") do
            if not ticked[id] and string.sub(id, 1, 7) ~= "trophy:" then -- trophies are not shared between the two
                ticked[id], found[id] = true, true
                n += 1
            end
        end
    end
    if n > 0 then
        save_ticks()
        recount()
        parts.session.imported()
        brought, brought_told, parts.quiet = brought + n, false, 0
        log(n .. " ticks brought over from the other copy")
    end
    return n
end
do
    local text = vise.storage.get("import")
    if text ~= nil then
        take_ticks(text)
        vise.storage.remove("import")
    end
end
local imports: { string } = {}
vise.events.on("completionist_import", function(text: any)
    if type(text) == "string" then
        table.insert(imports, text) -- taken on our own tick
    end
end)
local function take_imports()
    while #imports > 0 do
        parts.owed = (parts.owed or 0) + take_ticks(table.remove(imports, 1))
        if parts.unsaved == nil then -- only what is saved: the other file is emptied then. Else it asks again
            vise.events.emit("completionist_import_done", parts.owed)
            parts.owed = 0
        end
    end
    if not brought_told and parts.quiet < 4 then
        parts.quiet += 1 -- more may come: they are sent a few hundred at a time
    elseif not brought_told then
        brought_told = true
        UI.notify(F("%d ticks were brought over from your other copy of the mod.", brought), { title = "CompletionistVI" })
    end
end

-- Is this list on the map, the way it is shown now?
-- Left and right repeat while they are held. What they put on and off must not: one press, one time. The short
-- wait is for a button that the game reads as let go for a moment.
local since_switch = 1
local function switched(action: string): boolean
    if not Input.pressed(action) or (Input.state.held[action] or 0) > 0 or since_switch < 0.25 then
        return false
    end
    since_switch = 0
    return true
end

local function on_map(cat: any): boolean
    local i = shade_index("list-" .. cat.id)
    return i ~= nil and shades[i].view == filter
end

-- Does any spot of the list have a place?
local function placed(cat: any): boolean
    if cat.placed == nil then
        cat.placed = false
        for _, s in ipairs(cat.spots) do
            cat.placed = cat.placed or not s.nowhere
        end
    end
    return cat.placed
end

-- Can this list go on the map as a whole?
local function can_map(cat: any): boolean
    return not cat.areas and not cat.mixed and placed(cat)
end

-- Search: what its module needs from the menu.
parts.menu = { L = L, F = F, log = log, fold = fold, capitals = capitals, where = where, vague = vague, distance = distance, found = found,
    lists = cats, box = { x = X, y = Y, w = W, h = H }, screen = screen, show = function()
        parts.fold_in()
        parts.filter = filter
        filter = 3 -- found or not, it is what was asked for
        parts.fold_out(parts.search.cat, PAGES[page_i].lines[line_i])
    end } :: any
parts.search.use(parts.menu)

function screen.update(_self: any, dt: number): boolean
    age += dt
    news_age += dt
    parts.fold_age += dt
    local lines = PAGES[page_i].lines
    if parts.search.wanted then -- Enter came before the search was through: a moment more
        parts.search.step()
        if parts.search.done then
            parts.search.wanted = false
            parts.menu.show()
        end
        return true
    end
    if open_cat ~= nil and parts.fold() == 0 then
        parts.fold_in() -- its line is gone: Sessions only has what went up
    end
    line_i = math.min(line_i, #lines)
    local _, more = parts.fold()
    parts.go_to(step(parts.row(), #lines + more))
    if Input.pressed("tab_left") or Input.pressed("tab_right") then
        parts.turn(page_i + (if Input.pressed("tab_right") then 1 else -1))
        return true
    end
    if parts.at == "line" then
        local line = lines[line_i]
        local cat = by_id[line.cat or ""]
        if line.action ~= nil and Input.pressed("accept") then
            if line.action == "report" then
                report()
            elseif line.action == "search" then
                parts.search.open()
            elseif line.action == "clear" then
                clear_map()
                table.clear(parts.last_time) -- not those of last time either
                table.clear(parts.jobs)
                remember()
            else
                if not unshade(ALL) then
                    shade_everything()
                end
                remember(ALL)
            end
            read_line(line)
        elseif line.set ~= nil and (Input.pressed("accept") or Input.pressed("right") or Input.pressed("left")) then
            change(line.set, if Input.pressed("left") then -1 else 1)
            read_line(line)
            if line.set.id == "hint" or line.set.id == "shown" or line.set.id == "size" then
                parts.redraw = 0.3 -- once it stands still: drawing many lists at every step of a held button takes too much memory
                parts.redraw_hint = parts.redraw_hint or line.set.id == "hint"
            end
        elseif Input.pressed("accept") and line.trophy ~= nil then
            if line.auto then
                UI.notify(L(if line.count == "others" or line.count == "sets" then "This one is counted from your lists and ticks."
                    else "The game's own count says that this one is done."), { title = line.name })
            else
                found[line.trophy] = if found[line.trophy] then nil else true
                ticked[line.trophy] = found[line.trophy]
                log("trophy by hand, " .. (if found[line.trophy] then "done: " else "not done: ") .. line.trophy)
                save_ticks()
                parts.trophies.read()
            end
        elseif Input.pressed("accept") and line.page ~= nil then
            for i, p in ipairs(PAGES) do
                if p.name == line.page then
                    parts.turn(i)
                    break
                end
            end
        elseif Input.pressed("accept") and cat ~= nil then
            if parts.open_line == line then
                parts.fold_in()
            else
                parts.fold_out(cat, line)
            end
        elseif Input.pressed("accept") and line.cat == nil and line.hint ~= nil then
            UI.notify(L(line.hint), { title = L(line.name) }) -- a count with no list behind it
        elseif cat ~= nil and can_map(cat) and switched("left") then
            if not unshade("list-" .. cat.id) then
                unshade(ALL) -- only what is picked
                shade_list(cat, 1)
            end
            remember(cat.id)
        elseif Input.pressed("extra") and cat ~= nil then
            go_nearest(cat)
        elseif Input.pressed("alt") then
            if target ~= nil or tour ~= nil or looked_for() ~= nil then
                end_tour()
                drop_target()
            elseif cat ~= nil and not cat.areas and cat ~= near_cat then
                start_tour(cat)
            end
        elseif Input.pressed("back") then
            if open_cat == nil then
                return false
            end
            parts.fold_in()
        end
        keep_in_view()
        return true
    end
    local s = if parts.at == "spot" then list[spot_i] else nil
    if Input.pressed("back") then
        parts.fold_in()
        return true
    elseif parts.at == "show" and (Input.pressed("accept") or Input.pressed("left") or Input.pressed("right")) then
        filter = (filter - 1 + (if Input.pressed("left") then -1 else 1)) % #FILTERS + 1
        spot_i = 1
        build_list()
    elseif parts.at == "sort" and (Input.pressed("accept") or Input.pressed("left") or Input.pressed("right")) then
        local i = table.find(parts.sorts, parts.how) or 1
        set.sort = parts.sorts[(i - 1 + (if Input.pressed("left") then -1 else 1)) % #parts.sorts + 1]
        parts.keep_settings()
        log("sorted by " .. set.sort)
        spot_i = 1
        build_list()
    elseif Input.pressed("extra") then
        if not open_cat.areas and (s == nil or s.areas == nil) then
            go_nearest(open_cat)
        elseif s ~= nil and target == s then
            clear_target()
        elseif s ~= nil then
            distance(s)
            set_target(s)
        end
    elseif can_map(open_cat) and switched("left") then
        if on_map(open_cat) then
            unshade("list-" .. open_cat.id)
        else
            unshade(ALL)
            shade_list(open_cat, filter)
        end
        remember(open_cat.id)
    elseif s ~= nil and switched("right") and (s.code ~= nil or (set.hint > 0 and s.cat.hidden and not found[s.id])) then
        revealed[s.id] = if revealed[s.id] then nil else true
        hints_changed(s)
    elseif s ~= nil and s.areas ~= nil and Input.pressed("accept") then
        if not unshade(s.id) then
            shade(s.id, s.name, s.areas, s.cat)
        end
    elseif s ~= nil and Input.pressed("accept") and not s.nowhere then
        if going(s) then
            drop_target()
        else
            set_target(s)
        end
    elseif s ~= nil and (Input.pressed("alt") or (s.nowhere and Input.pressed("accept"))) then
        log((if found[s.id] then "by hand, not found: " else "by hand, found: ") .. s.id)
        set_found(s, not found[s.id])
        local c = s.cat
        if found[s.id] and (c.kind ~= nil or c.base ~= nil) and not told_own[c.id] then
            told_own[c.id] = true
            UI.notify(L("Ticked in this list. The count on the page is the game's own: it goes up when the game ticks it."), { title = L(c.name) })
        end
        if going(s) then
            drop_target()
        end
        if here == s then
            here = nil
        end
        build_list()
    end
    keep_in_view()
    return true
end

local function bar(x: number, y: number, w: number, part: number)
    Draw.rect(x, y, w, 4, C.track)
    if part > 0 then
        Draw.rect(x, y, math.max(4, w * math.min(1, part)), 4, if part >= 0.9999 then C.good else C.accent)
    end
end

local function star(x: number, y: number, size: number, c: any)
    if not LOOK.icon("nextup", x, y, size, c) then
        Draw.rect(x + size * 0.2, y + size * 0.2, size * 0.6, size * 0.6, c, 45)
    end
end

-- The rows. The writing goes first, then the icons of all rows, then their bars, then the marks: a full frame then
-- misses a mark, not a name.
type Row = { label: string, value: string, icon: string?, tint: { number }?, on: boolean, dim: boolean?, done: boolean?, part: number?, marks: { { any } }?, set: boolean?,
    fold: string?, -- it has a list: the sign at its end ("fold" when that is open)
    inside: boolean?, -- a row of the open list
    split: boolean? } -- the first one of the next set
local function letters(s: string): number
    return #(string.gsub(s, "%s", ""))
end
local function rows(a: { Row })
    -- Every letter is a piece. When they would not all fit, the longest names get shorter, so that none is missing;
    -- the one picked stays whole.
    local room = ENOUGH - Draw.count() - 3 -- the row picked is three
    local long = 0
    for _, l in ipairs(a) do
        room -= (if l.done and not l.on then 1 else letters(l.value)) + 1 + (if l.set and l.on then 2 else 0) + (if (l.part or 0) > 0 then 1 else 0) + (if l.fold ~= nil then 1 else 0) + (if l.split then 1 else 0)
        if l.on then
            room -= letters(l.label)
        else
            long = math.max(long, letters(l.label))
        end
    end
    while long > 8 do
        local sum = 0
        for _, l in ipairs(a) do
            sum += if l.on then 0 else math.min(letters(l.label), long)
        end
        if sum <= room then
            break
        end
        long -= 1
    end
    for _, l in ipairs(a) do
        if not l.on and letters(l.label) > long then
            local s = l.label
            while letters(s) > long - 2 do
                s = string.sub(s, 1, -2)
            end
            l.label = (string.gsub(string.gsub(s, "[\xC2-\xDF]$", ""), "[%s%(]+$", "")) .. ".." -- not half a letter
        end
    end
    local later: { { () -> () } } = { {}, {}, {}, {} }
    for n, l in ipairs(a) do
        local y = Y + HEAD_H + (n - 1) * ROW_H
        local on = l.on
        local up = if l.part ~= nil then 5 else 0
        local left, right = X + PAD + (if l.inside then 34 else 0), X + W - PAD
        local tx = left + 44
        if l.fold ~= nil then
            local at = right - 18
            table.insert(later[2], function()
                LOOK.icon(l.fold :: string, at, y + 16 - up, 20, if on then C.ink elseif l.fold == "fold" then C.accent else C.soft)
            end)
            right -= 28
        end
        if l.split then
            table.insert(later[3], function()
                Draw.rect(left, y - 1, right - left, 2, C.line)
            end)
        end
        if on then
            LOOK.pill(X + 12, y + 1, W - 24, ROW_H - 2, C.accent)
        end
        local w = 24
        if l.done and not on then -- a tick says it all
            table.insert(later[1], function()
                LOOK.icon("check", right - 24, y + 13 - up, 24, C.good)
            end)
        elseif l.set and on then
            LOOK.icon("forth", right - 16, y + 18, 18, C.ink)
            w = Draw.text(l.value, right - 24, y + 15, { size = 22, color = C.ink, align = "right", face = "bold" })
            LOOK.icon("back", right - 24 - w - 24, y + 18, 18, C.ink)
            w += 48
        elseif l.value ~= "" then
            w = Draw.text(l.value, right, y + 16 - up, { size = 22, color = if on then C.ink elseif l.set then C.accent else C.soft, align = "right" })
        end
        local marks = l.marks or {}
        local lw = Draw.text(l.label, tx, y + 13 - up, { size = 25, color = if on then C.ink elseif l.dim then C.soft else C.text,
            max_width = right - tx - w - 16 - #marks * 26 })
        if l.icon ~= nil then
            table.insert(later[1], function()
                LOOK.icon(l.icon :: string, left, y + 11, 32, if on then C.ink elseif l.tint ~= nil then l.tint elseif l.dim then C.soft else C.accent)
            end)
        end
        local part, bar_to = l.part, X + W - PAD
        if part ~= nil then
            if part > 0 then
                table.insert(later[2], function()
                    Draw.rect(tx, y + ROW_H - 12, math.max(4, (bar_to - tx) * part), 4, if on then C.ink elseif part >= 0.9999 then C.good else C.accent)
                end)
            end
            table.insert(later[4], function()
                Draw.rect(tx + (bar_to - tx) * part, y + ROW_H - 12, (bar_to - tx) * (1 - part), 4, if on then { C.ink[1], C.ink[2], C.ink[3], 0.25 } else C.track)
            end)
        end
        for i, m in ipairs(marks) do
            table.insert(later[3], function()
                LOOK.icon(m[1], tx + lw + 8 + (i - 1) * 26, y + 16 - up, 20, if on then C.ink else m[2])
            end)
        end
    end
    for _, kind in ipairs(later) do
        for _, f in ipairs(kind) do
            if Draw.count() >= ENOUGH then
                return
            end
            f()
        end
    end
end

-- Where the rows shown are in a longer page or list.
local function scroll_bar(n: number) -- n: how many rows there are
    if n > ROWS then
        local track = ROWS * ROW_H
        local h = math.max(30, track * ROWS / n)
        Draw.rect(X + W - 7, Y + HEAD_H + (track - h) * (top_row - 1) / (n - ROWS), 4, h, C.soft)
    end
end

-- A button's name; with PlayStation names its symbol. Returns the width. Outlines are a shape with a smaller one on
-- top: the game draws a limited number of pieces.
local function button_name(action: string, x: number, y: number): number
    if action == "left" then -- an arrow: the same on keys and pads
        LOOK.icon("back", x, y + 3, 18, C.accent)
        return 18
    end
    local name = Input.name(action)
    local ps = glyphs_now == "ps" and Input.device() == "pad"
    if ps and name == "Square" then
        Draw.rect(x, y + 4, 16, 16, C.accent)
        Draw.rect(x + 2.5, y + 6.5, 11, 11, C.panel)
        return 16
    elseif ps and name == "Triangle" then
        Draw.shape("tri_down", x - 2, y - 3, 22, 30, C.accent, 180)
        Draw.shape("tri_down", x + 3, y + 5, 12, 16, C.panel, 180)
        return 18
    elseif ps and name == "O" then
        Draw.shape("circle", x, y + 3, 18, 18, C.accent)
        Draw.shape("circle", x + 2.5, y + 5.5, 13, 13, C.panel)
        return 18
    end
    if ps and action == "accept" then
        return Draw.text(name, x, y - 5, { size = 30, color = C.accent, face = "bold" }) -- a small sign in this font
    end
    return Draw.text(name, x, y, { size = 20, color = C.accent, face = "bold" })
end

local function hints(a: { { string } })
    local x = X + PAD
    local y = Y + H - 40
    for _, h in ipairs(a) do
        local w = button_name(h[1], x, y)
        local w2 = Draw.text(L(h[2]), x + w + 7, y, { size = 20, color = C.text })
        x += w + w2 + 26
    end
end

parts.menu.hints = hints

-- The icon of a line: its list's, or one for what it is.
local LINE_ICONS = { Story = "story", ["Optional Tasks"] = "story", ["Narcotics Fenced"] = "drug", ["Jewelry Fenced"] = "watch", ["Marked Bills"] = "payday",
    ["Vehicles Fenced"] = "vehicle", Stunts = "stunts", ["All Stunts"] = "stunts", Challenges = "activities", ["Vaults Hit"] = "safe",
    Search = "search", ["Everything for 100%"] = "nextup", ["Clear the Map"] = "map", ["Report a Problem"] = "egg",
    pad = "arcade", near_pad = "near", near_key = "near", box = "nextup", order = "sort", go_on = "race", tour = "explore", theme = "art", lang = "book", reach = "near", say = "range", hint = "discover", shown = "card", size = "golf" }
local function line_icon(l: any): string
    if l.icon ~= nil then
        return l.icon
    elseif l.trophy ~= nil then
        return "trophy"
    end
    return LINE_ICONS[if l.set ~= nil then l.set.id else l.name] or (if l.cat == "near" then "near" elseif l.cat ~= nil then l.cat elseif l.set ~= nil then "gear" else "check")
end

-- The top: the pages, then the title, a percentage and its bar.
local function head()
    LOOK.panel(X, Y, W, H, HEAD_H - 8)
    local ty = Y + 14
    local key = { size = 18, color = C.soft, face = "bold" }
    local w1 = Draw.text(Input.name("tab_left"), X + PAD, ty + 7, key)
    local w2 = Draw.text(Input.name("tab_right"), X + W - PAD, ty + 7, { size = 18, color = C.soft, face = "bold", align = "right" })
    local from, to = X + PAD + w1 + 12, X + W - PAD - w2 - 12
    local step_w = (to - from) / #PAGES
    for i = 1, #PAGES do
        local x, on = from + (i - 1) * step_w, i == page_i
        if on then
            LOOK.pill(x + 2, ty, step_w - 4, 34, C.accent)
        end
        LOOK.icon(PAGE_ICONS[PAGES[i].name], x + step_w / 2 - 12, ty + 5, 24, if on then C.ink else C.soft)
    end
    local right, part = if overall ~= nil then string.format("%.1f%%", overall) else "-", (overall or 0) / 100
    if PAGES[page_i] == parts.trophies.page then
        right, part = string.format("%d/%d", parts.trophies.done, #parts.trophies.page.lines), parts.trophies.done / #parts.trophies.page.lines
    end
    local w = Draw.text(right, X + W - PAD, Y + 70, { size = 30, color = C.good, align = "right", face = "bold" })
    Draw.text(capitals(L(PAGES[page_i].name)), X + PAD, Y + 62, { size = 42, color = C.text, face = "condensed", max_width = W - PAD * 2 - w - 16 })
    bar(X + PAD, Y + 122, W - PAD * 2, part)
end

-- A line of the page as a row.
function parts.line_row(l: any, on: boolean): Row
    local plain = l.set ~= nil or l.action ~= nil or l.fixed or (l.trophy ~= nil and l.of == nil)
    local marks = {}
    if l.pct ~= nil and PAGES[page_i] ~= next_page then
        table.insert(marks, { "nextup", C.gold })
    end
    if l.cat ~= nil and (shade_index("list-" .. l.cat) ~= nil) then
        table.insert(marks, { "map", C.good })
    end
    if target ~= nil and target.cat.id == l.cat then
        table.insert(marks, { "near", C.good })
    end
    local open = open_cat ~= nil and l == parts.open_line
    return { label = L(l.name), value = if open and l.action == "search" then "\"" .. parts.search.query .. "\"" else L(l.value or "-"), icon = line_icon(l),
        on = on, dim = not open and (l.done == true or l.dim == true), done = l.done == true,
        tint = if l.trophy ~= nil then parts.trophies.tint(l.grade, C.panel[1] > 128) else nil,
        part = if plain then nil else l.part or 0, marks = marks, set = l.set ~= nil,
        fold = if open then "fold" elseif l.cat ~= nil and l.trophy == nil then "unfold" else nil }
end

-- A row of the open list: its order (if there is a choice) and its view, then come the spots.
function parts.inner_row(row: number, on: boolean): Row
    local i = row - parts.tops
    if i < 0 then
        return { label = L("Sort"), value = parts.sort.name(parts.how, open_cat, L), icon = "sort", on = on, set = true, inside = true }
    elseif i == 0 then
        return { label = L("Show"), value = L(FILTERS[filter]), icon = "discover", on = on, set = true, inside = true }
    end
    local s, above = list[i], list[i - 1]
    if s == nil then
        return { label = L(if filter == 1 then "All found." else "Nothing here yet."), value = "", on = on, dim = true, inside = true }
    end
    return { label = fold(s.name), value = where(s), icon = if going(s) then "near" elseif s.areas ~= nil and shade_index(s.id) ~= nil then "map"
        elseif filter == 3 and found[s.id] then "check" else s.cat.id, on = on, dim = found[s.id] == true, inside = true,
        split = parts.how == "group" and above ~= nil and parts.sort.group(s, open_cat) ~= parts.sort.group(above, open_cat) }
end

function screen.draw(_self: any, _top: boolean)
    if parts.search.typing then
        return -- it draws the whole menu: the two together are too many pieces for a frame
    end
    Draw.set_alpha(math.min(1, age / 0.12))
    head()
    local shown: { Row } = {}
    local foot = Y + HEAD_H + ROWS * ROW_H + 12
    Draw.rect(X + PAD, foot - 6, W - PAD * 2, 1, C.line)
    local lines = PAGES[page_i].lines
    local fold_at, inner = parts.fold()
    local all, now = #lines + inner, parts.row()
    local seen = if parts.fold_age >= 0.14 then inner else math.min(inner, math.ceil(parts.fold_age / 0.14 * ROWS)) -- it folds out
    local first, last -- the rows of the open list that can be seen
    for k = 1, ROWS do
        local i = top_row + k - 1
        if fold_at > 0 and i > fold_at + seen then
            i += inner - seen
        end
        if i > all then
            break
        elseif fold_at > 0 and i > fold_at and i <= fold_at + inner and k > 1 then
            first, last = first or k, k
            table.insert(shown, parts.inner_row(i - fold_at, i == now))
        else -- a line; the one of a long list stays on top of it
            local n = if fold_at == 0 or i <= fold_at then i elseif i <= fold_at + inner then fold_at else i - inner
            table.insert(shown, parts.line_row(lines[n], i == now))
        end
    end
    if first ~= nil then
        local y = Y + HEAD_H + (first - 1) * ROW_H
        Draw.rect(X + 12, y, W - 24, (last - first + 1) * ROW_H, C.fold)
        Draw.rect(X + PAD + 15, y + 4, 3, (last - first + 1) * ROW_H - 8, C.accent)
    end
    scroll_bar(all)
    if parts.at == "line" then
        local l = lines[line_i]
        if news ~= "" and news_age < 8 then
            Draw.text(news, X + PAD, foot, { size = 20, color = C.good, wrap = W - PAD * 2 })
        else
            local tx = X + PAD
            if l.pct ~= nil then
                star(tx, foot + 1, 20, C.gold)
                tx += 28
            end
            Draw.text(L(l.hint), tx, foot, { size = 20, color = C.soft, wrap = X + W - PAD - tx })
        end
        local c = by_id[l.cat or ""]
        if c ~= nil then
            if near_line ~= l then
                near_line, near_text = l, ""
                local s = nearest(c)
                if s ~= nil and has_pos then
                    near_text = fold(F("Closest: %s, %s", s.name, where(s)))
                end
            end
            Draw.text(near_text, X + PAD, Y + H - 72, { size = 20, color = C.text, max_width = W - PAD * 2 })
        end
        local back = { "back", if open_cat ~= nil then "Back" else "Close" } -- an open list is folded in first
        if l.action ~= nil then
            hints({ { "accept", if l.action == "report" then "Save" elseif l.action == "clear" then "Clear" elseif l.action == "search" then "Open" else "Change" }, back })
        elseif l.set ~= nil then
            hints({ { "accept", "Change" }, back })
        elseif l.page ~= nil then
            hints({ { "accept", "Open" }, back })
        elseif l.cat ~= nil or l.trophy ~= nil then
            local h = { { "accept", if l == parts.open_line then "Close" elseif l.trophy == nil then "Open" elseif l.done then "Not done" else "Done" } }
            if l.auto then
                table.clear(h)
            end
            if c ~= nil and near_text ~= "" then
                table.insert(h, { "extra", "Nearest" })
            end
            if target ~= nil or tour ~= nil or looked_for() ~= nil then
                table.insert(h, { "alt", "Clear" })
            elseif c ~= nil and near_text ~= "" and not c.areas and c ~= near_cat then
                table.insert(h, { "alt", "Tour" })
            end
            if c ~= nil and can_map(c) then
                table.insert(h, { "left", if shade_index("list-" .. c.id) ~= nil then "Remove" else "Map" })
            end
            table.insert(h, back)
            hints(h)
        else
            hints({ back })
        end
        rows(shown)
        return
    end
    local cat = open_cat
    if parts.at ~= "spot" then
        Draw.text(L(if parts.at == "show" then "Which ones this list shows." else "The order of this list, and of the others you open."), X + PAD, foot, { size = 20, color = C.soft, wrap = W - PAD * 2 })
        hints(if cat.areas or not placed(cat) then { { "accept", "Change" }, { "back", "Back" } } else { { "accept", "Change" }, { "extra", "Nearest" }, { "back", "Back" } })
        rows(shown)
        return
    end
    local free = W - PAD * 2
    if can_map(cat) then
        local on = on_map(cat)
        free -= 20 + Draw.text(if on then L("On the map") .. "  " .. L(DPAD.left) .. " " .. L("Remove") else L(DPAD.left) .. " " .. L("Show on map"),
            X + W - PAD, Y + H - 72, { size = 20, color = if on then C.good else C.soft, align = "right" })
    end
    local tall = 0 -- the note; a long one needs the line of the count too
    local function count()
        if #list == 0 or tall > 56 then
            return
        end
        local at, all = F("%d of %d", spot_i, #list), L("Found") .. ": " .. cat.found .. "/" .. cat.total -- the line has the game's own count
        local both = at .. "    " .. all
        Draw.text(if Draw.text(both, 0, 0, { size = 20, measure = true }) <= free then both else at, X + PAD, Y + H - 72, { size = 20, color = C.soft })
    end
    local s = list[spot_i]
    if s ~= nil then
        local note = L(s.note or (if s.kept then "Where you got it." else ""))
        if s.left ~= nil and not found[s.id] then
            note ..= " " .. L(s.left)
        end
        if s.code ~= nil then
            note ..= (if note ~= "" then " " else "") .. (if revealed[s.id] then L(if string.find(s.code, ",") then "Codes: " else "Code: ") .. s.code else F("Press %s to show the code.", L(DPAD.right)))
        end
        if cat.mixed then
            note = L(s.cat.name) .. (if note ~= "" then ". " else "") .. note
        end
        if vague(s) then
            note = (if cat.mixed then L(s.cat.name) .. ". " else "") .. F("It is somewhere in a circle of %d m. Press %s to show the exact spot.", set.hint, L(DPAD.right))
        end
        if note ~= "" then
            local _, h = Draw.text(fold(note), X + PAD, foot, { size = 20, color = C.text, wrap = W - PAD * 2 })
            tall = h
        end
    end
    count()
    if cat.areas or (s ~= nil and s.areas ~= nil) then -- an animal, also as a match of a search
        hints({ { "accept", if s ~= nil and shade_index(s.id) ~= nil then "Hide areas" else "Show areas" },
            { "extra", if s ~= nil and target == s then "Clear" else "Route" }, { "alt", "Found" }, { "back", "Back" } })
        rows(shown)
        return
    end
    if s ~= nil and s.nowhere then
        hints({ { "accept", if found[s.id] then "Not found" else "Found" }, { "back", "Back" } })
        rows(shown)
        return
    end
    hints({ { "accept", if going(s) then "Clear" else "Route" },
        { "alt", if s ~= nil and found[s.id] then "Not found" else "Found" }, { "extra", "Nearest" }, { "back", "Back" } })
    rows(shown)
end

-- The pad shortcut is read through the game's own controls first, so every pad
-- the game sees works (DualSense and streamed pads too), then through VISE.
local GAME_BUTTONS: { [string]: { string } } = {
    R3 = { "INPUT_FRONTEND_RS", "INPUT_SCRIPT_RS", "INPUT_LOOK_BEHIND" },
    L3 = { "INPUT_FRONTEND_LS", "INPUT_SCRIPT_LS" },
    DPAD_UP = { "INPUT_SCRIPT_PAD_UP", "INPUT_FRONTEND_UP" },
    DPAD_LEFT = { "INPUT_SCRIPT_PAD_LEFT", "INPUT_FRONTEND_LEFT" },
    DPAD_RIGHT = { "INPUT_SCRIPT_PAD_RIGHT", "INPUT_FRONTEND_RIGHT" },
    DPAD_DOWN = { "INPUT_SCRIPT_PAD_DOWN", "INPUT_FRONTEND_DOWN" },
}
-- In a vehicle the game turns its menu controls off, so the D-pad is not "pressed" there.
-- The raw value of the same controls still moves, and the vehicle's own controls are tried too.
local VEHICLE_BUTTONS: { [string]: { string } } = {
    R3 = { "INPUT_VEH_LOOK_BEHIND" },
    L3 = { "INPUT_VEH_HORN" },
    -- the D-pad in a vehicle (found in game, build 1.0.2.1)
    DPAD_UP = { "INPUT_INTERACT_OPTION1" },
    DPAD_DOWN = { "INPUT_REVEAL_HUD", "INPUT_INTERACT_OPTION2" },
    DPAD_LEFT = { "INPUT_PLAYER_MENU" },
    DPAD_RIGHT = { "INPUT_DETONATE" },
}
-- Pressed while R3 is held but the second button is not seen: logged once each, to learn the names.
local PROBE = { "INPUT_VEH_SELECT_NEXT_WEAPON", "INPUT_VEH_SELECT_PREV_WEAPON", "INPUT_VEH_RADIO_WHEEL", "INPUT_VEH_NEXT_RADIO",
    "INPUT_VEH_PREV_RADIO", "INPUT_VEH_HEADLIGHT", "INPUT_VEH_CIN_CAM", "INPUT_VEH_DUCK", "INPUT_VEH_ROOF", "INPUT_VEH_HORN",
    "INPUT_VEH_HYDRAULICS_CONTROL_TOGGLE", "INPUT_VEH_TRANSFORM", "INPUT_VEH_SPECIAL", "INPUT_VEH_EXIT", "INPUT_PHONE",
    "INPUT_CELLPHONE_DOWN", "INPUT_CELLPHONE_UP", "INPUT_SELECT_WEAPON", "INPUT_WEAPON_WHEEL_NEXT", "INPUT_WEAPON_WHEEL_PREV",
    "INPUT_SELECT_NEXT_WEAPON", "INPUT_SELECT_PREV_WEAPON", "INPUT_CHARACTER_WHEEL", "INPUT_INTERACTION_MENU", "INPUT_DETONATE",
    "INPUT_CONTEXT", "INPUT_CONTEXT_SECONDARY", "INPUT_FRONTEND_DOWN", "INPUT_SCRIPT_PAD_DOWN" , "INPUT_VEH_ACCELERATE", "INPUT_VEH_BRAKE", "INPUT_VEH_HANDBRAKE", "INPUT_VEH_LOOK_LEFT", "INPUT_VEH_LOOK_RIGHT",
    "INPUT_VEH_AIM", "INPUT_VEH_ATTACK", "INPUT_VEH_ATTACK2", "INPUT_VEH_PASSENGER_AIM", "INPUT_VEH_PASSENGER_ATTACK", "INPUT_VEH_DROP_PROJECTILE",
    "INPUT_VEH_GRAPPLING_HOOK", "INPUT_VEH_SHUFFLE", "INPUT_VEH_PUSHBIKE_SPRINT", "INPUT_VEH_SUB_ASCEND", "INPUT_VEH_SUB_DESCEND",
    "INPUT_VEH_FLY_UNDERCARRIAGE", "INPUT_VEH_FLY_COUNTER", "INPUT_VEH_CAR_JUMP", "INPUT_VEH_ROCKET_BOOST", "INPUT_VEH_PARACHUTE",
    "INPUT_VEH_BIKE_WINGS", "INPUT_VEH_TRACTION_TOGGLE", "INPUT_VEH_MOUSE_CONTROL_OVERRIDE", "INPUT_VEH_SLOWMO_UP_ONLY",
    "INPUT_VEH_HOTWIRE_LEFT", "INPUT_VEH_HOTWIRE_RIGHT", "INPUT_VEH_STUNT_UD", "INPUT_VEH_CINEMATIC_UP_ONLY", "INPUT_VEH_CINEMATIC_DOWN_ONLY",
    "INPUT_VEH_SPECIAL_ABILITY_FRANKLIN", "INPUT_VEH_LOOK_BEHIND", "INPUT_LOOK_BEHIND", "INPUT_SCRIPT_RS", "INPUT_FRONTEND_RS",
    "INPUT_SCRIPT_PAD_UP", "INPUT_SCRIPT_PAD_LEFT", "INPUT_SCRIPT_PAD_RIGHT", "INPUT_FRONTEND_UP", "INPUT_FRONTEND_LEFT", "INPUT_FRONTEND_RIGHT",
    "INPUT_FRONTEND_ACCEPT", "INPUT_FRONTEND_CANCEL", "INPUT_FRONTEND_X", "INPUT_FRONTEND_Y", "INPUT_FRONTEND_PAUSE", "INPUT_FRONTEND_SELECT",
    "INPUT_SCRIPT_RUP", "INPUT_SCRIPT_RDOWN", "INPUT_SCRIPT_RLEFT", "INPUT_SCRIPT_RRIGHT", "INPUT_SCRIPT_LB", "INPUT_SCRIPT_RB", "INPUT_SCRIPT_SELECT",
    "INPUT_MAP_POI", "INPUT_MULTIPLAYER_INFO", "INPUT_SPECIAL_ABILITY", "INPUT_RADIO_WHEEL", "INPUT_ENTER", "INPUT_COVER", "INPUT_RELOAD" }
local VISE_NAME: { [string]: string } = { R3 = "RS", L3 = "LS" } -- what VISE calls the stick buttons
local said: { [string]: boolean } = {}
-- The PS5 version reads the controller itself, and only that: the game's own names for the buttons come a little
-- later there, so one press would count twice, and the stick you walk and steer with presses them too.
local function own_pad(): boolean
    return PS5 and (vise.input :: any).pad_connected()
end
local function pressed(name: string): boolean
    local ok, on = pcall(Draw.native_call, "PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, vise.joaat(name))
    if ok and on == true then
        return true
    end
    if own_pad() then
        return false
    end
    local ok2, v = pcall(Draw.native_call, "PAD::GET_CONTROL_UNBOUND_NORMAL", "i32,u32->f32", 0, vise.joaat(name))
    return ok2 and type(v) == "number" and math.abs(v) > 0.5
end
local function held(button: string): boolean
    for _, list in ipairs(if own_pad() then {} else { GAME_BUTTONS[button] or {}, VEHICLE_BUTTONS[button] or {} }) do
        for _, name in ipairs(list) do
            if pressed(name) then
                if not said[name] then
                    said[name] = true
                    log(button .. " is read as " .. name)
                end
                return true
            end
        end
    end
    return vise.input.pad_is_down((VISE_NAME[button] or button) :: any)
end
local function probe()
    for _, name in ipairs(PROBE) do
        if not said["probe " .. name] and pressed(name) then
            said["probe " .. name] = true
            log("with the stick held, the game also sees " .. name)
        end
    end
end

-- In a vehicle the game passes the D-pad on under other names (found in game, build 1.0.2.1). The menu
-- reads one name of each button and switches the others off; on foot it switches off all but walking.
local CAR_READ: { [string]: string } = { up = "INPUT_INTERACT_OPTION1", down = "INPUT_REVEAL_HUD",
    right = "INPUT_DETONATE", left = "INPUT_PLAYER_MENU", tab_left = "INPUT_VEH_AIM", tab_right = "INPUT_VEH_ATTACK",
    extra = "INPUT_LOOT" }
local CAR_BLOCK = { "INPUT_INTERACT_OPTION2", "INPUT_VEH_ROOF", "INPUT_VEH_GRAPPLING_HOOK", "INPUT_QUICK_USE_ITEM",
    "INPUT_VEH_SHUFFLE", "INPUT_VEH_DROP_PROJECTILE", "INPUT_PICKUP",
    "INPUT_VEH_HEADLIGHT", "INPUT_CONTEXT", "INPUT_TALK", "INPUT_VEH_PASSENGER_AIM", "INPUT_VEH_PASSENGER_ATTACK" }
local FOOT_BLOCK = { "INPUT_TOGGLE_HOLSTER", "INPUT_OPEN_WHEEL_MENU", "INPUT_OPEN_SATCHEL_MENU", "INPUT_SELECT_WEAPON",
    "INPUT_SELECT_NEXT_WEAPON", "INPUT_SELECT_PREV_WEAPON", "INPUT_WEAPON_WHEEL_NEXT", "INPUT_WEAPON_WHEEL_PREV",
    "INPUT_WEAPON_SPECIAL", "INPUT_WEAPON_SPECIAL_TWO", "INPUT_ATTACK", "INPUT_ATTACK2", "INPUT_AIM", "INPUT_MELEE_ATTACK",
    "INPUT_MELEE_ATTACK_LIGHT", "INPUT_MELEE_ATTACK_HEAVY", "INPUT_MELEE_ATTACK_ALTERNATE", "INPUT_MELEE_BLOCK", "INPUT_JUMP",
    "INPUT_SPRINT", "INPUT_DUCK", "INPUT_DIVE", "INPUT_COVER", "INPUT_RELOAD", "INPUT_ENTER", "INPUT_CONTEXT",
    "INPUT_CONTEXT_SECONDARY", "INPUT_TALK", "INPUT_PHONE", "INPUT_DETONATE", "INPUT_THROW_GRENADE", "INPUT_INTERACTION_MENU",
    "INPUT_CHARACTER_WHEEL", "INPUT_SPECIAL_ABILITY", "INPUT_LOOK_BEHIND", "INPUT_HUD_SPECIAL", "INPUT_MAP_POI",
    "INPUT_INTERACT_LOCKON", "INPUT_INTERACT_OPTION1", "INPUT_INTERACT_OPTION2", "INPUT_LOOT", "INPUT_PICKUP",
    "INPUT_QUICK_USE_ITEM", "INPUT_REVEAL_HUD", "INPUT_PLAYER_MENU", "INPUT_EMOTE_ACTION", "INPUT_EMOTE_GREET", "INPUT_WHISTLE",
    "INPUT_CAMERA_SWITCH", "INPUT_SWITCH_SHOULDER", "INPUT_NEXT_CAMERA", "INPUT_PHOTO_MODE" }
-- Off while letters are typed, because they are also W, A, S, D and the car's keys.
parts.walking = { "INPUT_MOVE_LR", "INPUT_MOVE_UD", "INPUT_MOVE_UP_ONLY", "INPUT_MOVE_DOWN_ONLY", "INPUT_MOVE_LEFT_ONLY", "INPUT_MOVE_RIGHT_ONLY",
    "INPUT_VEH_MOVE_LR", "INPUT_VEH_MOVE_UD", "INPUT_VEH_ACCELERATE", "INPUT_VEH_BRAKE", "INPUT_VEH_HANDBRAKE", "INPUT_VEH_EXIT", "INPUT_VEH_HORN" }
local driving = false
-- No shooting and no weapon taken out while the menu is open (the game also acts on buttons by names we
-- do not know). Weapon selection goes back on when the menu closes.
local weapons_held, weapons_said = false, false
local function hold_weapons(on: boolean)
    local ok_p, player = pcall(Draw.native_call, "PLAYER::PLAYER_ID", "->i32")
    if on and not driving and ok_p and type(player) == "number" then -- in a vehicle L1 is read, and the game would not let it through
        pcall(Draw.native_call, "PLAYER::DISABLE_PLAYER_FIRING", "i32,b->", player, true)
    end
    if on == weapons_held then
        return
    end
    weapons_held = on
    local ok, ped = pcall(Draw.native_call, "PLAYER::PLAYER_PED_ID", "->h")
    if not ok then
        return
    end
    local done = pcall(Draw.native_call, if on then "WEAPON::_DISABLE_WEAPON_SELECTION_FOR_PED" else "WEAPON::_ENABLE_WEAPON_SELECTION_FOR_PED", "h->", ped)
    if not weapons_said then
        weapons_said = true
        local ok2, now = pcall(Draw.native_call, "WEAPON::_IS_WEAPON_SELECTION_DISABLED_FOR_PED", "h->b", ped)
        log(string.format("weapons held while the menu is open: call %s, the game says %s", tostring(done), if ok2 then tostring(now) else "?"))
    end
end
local function block_list(list: { string })
    for _, name in ipairs(list) do
        pcall(Draw.native_call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, vise.joaat(name), false)
    end
end
-- The kit hands its readers and its switch-off over once, on its first tick with the game: add to both.
do
    local hand_over = Input.use_game_controls
    Input.use_game_controls = function(readers: { [string]: () -> boolean }, block: (() -> ())?)
        for action, name in pairs(CAR_READ) do
            local own = readers[action]
            if own ~= nil then
                local both = function(): boolean
                    if own() then
                        return true
                    end
                    if not driving or own_pad() or action == "down" and parts.same_press then
                        return false
                    end
                    local on = pressed(name)
                    if on and not said["car " .. action] then
                        said["car " .. action] = true
                        log("in a vehicle, " .. action .. " is read as " .. name)
                    end
                    return on
                end
                readers[action] = both
                for raw, a in pairs({ DPAD_UP = "up", DPAD_DOWN = "down", DPAD_LEFT = "left", DPAD_RIGHT = "right" }) do
                    if a == action then
                        readers["raw:" .. raw] = both
                    end
                end
            end
        end
        if PS5 then
            for action, read in pairs(table.clone(readers)) do
                readers[action] = function(): boolean
                    return not own_pad() and read()
                end
            end
        end
        log("controls: the D-pad in vehicles and the on-foot switch-off are in")
        hand_over(readers, function()
            if block ~= nil then
                block()
            end
            block_list(if driving then CAR_BLOCK else FOOT_BLOCK)
            if parts.search.by_keyboard() then
                block_list(parts.walking)
            end
            hold_weapons(true)
            if driving then -- R3 reaches the game as "look behind" there: the shortcut must still close the menu
                pcall(Draw.native_call, "PAD::ENABLE_CONTROL_ACTION", "i32,u32,b->", 0, vise.joaat("INPUT_LOOK_BEHIND"), true)
                if held("R3") or parts.same_press then -- and so must the second button of the shortcut
                    local name = if set.pad == "sticks" then "INPUT_VEH_HORN" else "INPUT_INTERACT_OPTION2"
                    pcall(Draw.native_call, "PAD::ENABLE_CONTROL_ACTION", "i32,u32,b->", 0, vise.joaat(name), true)
                end
            end
        end)
    end
end

local combo_was = false
-- A handle is a 16-byte string in VISE (a number in the PS5 version); all zero means none.
local function real_handle(h: any): boolean
    if type(h) == "number" then
        return h > 0
    end
    return type(h) == "string" and #h == 16 and h ~= string.rep("\0", 16)
end
local function in_vehicle(): boolean
    local ok, ped = pcall(vise.native.call, "PLAYER::PLAYER_PED_ID", "->h")
    if not ok or not real_handle(ped) then
        return false
    end
    local ok2, veh = pcall(vise.native.call, "PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
    if not ok2 and not said["car check"] then
        said["car check"] = true
        log("the vehicle check failed: " .. tostring(veh))
    end
    return ok2 and real_handle(veh)
end
local drive_check = 0
local function pad_shortcut(dt: number)
    if parts.search.by_keyboard() then
        return -- letters are buttons for the game: C is R3, S is down
    end
    drive_check -= dt
    if drive_check <= 0 then
        drive_check = 0.5
        local now = in_vehicle()
        if now ~= driving then
            driving = now
            log(if now then "in a vehicle" .. (if (vise.input :: any).pad_connected ~= nil and (vise.input :: any).pad_connected() then ", the controller is seen by VISE" else ", VISE sees no controller") else "on foot")
        end
    end
    local state: { [string]: boolean } = {} -- each button is read once
    local function both(id: string, learn: boolean): boolean
        for i, b in ipairs(PADS[id]) do
            if state[b] == nil then
                state[b] = held(b)
            end
            if not state[b] then
                if i > 1 and learn then
                    probe()
                end
                return false
            end
        end
        return true
    end
    local down = both(set.pad, true)
    if down and not combo_was then
        Input.set_device("pad")
        UI.toggle_open(screen)
    end
    -- In a vehicle the game passes D-pad down on under one name when it is pressed, and under another for a moment when
    -- it is let go: until the stick is let go as well, that is the same press.
    combo_was = down or combo_was and driving and state[PADS[set.pad][1]] == true
    parts.same_press = combo_was or parts.same_press and driving and held("DPAD_DOWN") -- nor does it move the selection
    local closest = set.near_pad ~= "off" and not down and both(set.near_pad, false)
    if set.near_pad ~= "off" and set.near_pad ~= "sticks" then
        -- The game can take running forward for "up", and the stick is pressed to look behind: up has to come second.
        local pair = PADS[set.near_pad]
        if not state[pair[1]] then
            parts.armed = false
        elseif down then
            parts.armed = nil -- this press was for the menu: the stick has to be let go first
        elseif parts.armed == false and state[pair[2]] == false then
            parts.armed = true
        end
        closest = closest and parts.armed == true
    end
    -- D-pad up is also the game's phone button: off from the stick's press until both are let go.
    for _, id in ipairs({ set.pad, set.near_pad }) do
        local pair = PADS[id]
        if pair ~= nil and pair[2] == "DPAD_UP" then
            if state[pair[1]] then
                parts.no_phone = true
            elseif parts.no_phone and not held(pair[2]) then
                parts.no_phone = false
            end
            if parts.no_phone then
                block_list({ "INPUT_PHONE" })
            end
            break
        end
    end
    if closest and not parts.combo_was and not UI.busy() then
        parts.go_closest()
        if driving and PADS[set.near_pad][2] == "DPAD_DOWN" then
            parts.armed = nil -- see above
        end
    end
    parts.combo_was = closest
end

-- The progress box ------------------------------------------------------------------------

-- The first list on the map.
function parts.on_map(): any
    for _, s in ipairs(shades) do
        if string.sub(s.key, 1, 5) == "list-" then
            return s.cat
        end
    end
    return nil
end
UI.hud(function()
    if set.box ~= "off" and has_pos and overall ~= nil and not UI.busy() then
        parts.box.draw(set.box, overall, L)
    end
end)

-- The tick --------------------------------------------------------------------------------

local check, shade_check = 0, 0
local was_open = false
vise.on_tick(function(dt: number)
    since_switch += dt
    if parts.redraw ~= nil then
        parts.redraw -= dt
        if parts.redraw <= 0 then
            local all = parts.redraw_hint
            parts.redraw, parts.redraw_hint = nil, nil
            if all then
                hints_changed(nil)
            else
                shade_again(nil)
            end
        end
    end
    if vise.native.available() then
        parts.work()
        pad_shortcut(dt)
        paint_more()
        PINS.tick()
    end
    UI.tick(dt)
    if not PS5 and Input.combo("completionist-" .. set.key, set.key, nil) then
        UI.toggle_open(screen)
    end
    if not vise.native.available() then
        return
    end
    if not PS5 and set.near_key ~= "off" and Input.combo("completionist-near-" .. set.near_key, set.near_key, nil) and not UI.busy() then
        parts.go_closest()
    end
    GameUI.update()
    check += dt
    parts.time += math.min(dt, 0.25)
    if check < 0.5 then
        return
    end
    check = 0
    read_player()
    sync_next(if target ~= nil then target.cat elseif tour ~= nil then tour.cat elseif here ~= nil then here.cat else nil)
    go_on()
    near_line = nil
    mini_tick()
    near_say(screen.is_open)
    shade_check += 1
    if shade_check >= 10 then
        shade_check = 0
        if parts.unsaved ~= nil and parts.unsaved < 20 then
            save_ticks()
        end
        keep_shades()
        bring_lists_back()
        read_pages()
        parts.keep_session()
    end
    parts.box.look(if target ~= nil then target.cat elseif tour ~= nil then tour.cat elseif here ~= nil then here.cat else parts.on_map())
    if screen.is_open then
        read_pages()
        if not was_open then
            since_last()
        end
    end
    if not screen.is_open and weapons_held then
        hold_weapons(false)
    end
    was_open = screen.is_open
    take_imports()
    local t = target
    if t ~= nil then
        target_age += 1
        if has_pos and not parts.redraw_hint and distance(t) < (if vague(t) then set.hint else ARRIVE) then -- the new hint area is not drawn yet
            clear_target()
            told[t.id] = true -- no "nearby" message for it as well
            if tour ~= nil and tour.stops[tour.i] == t then
                tour.there = true
            end
            UI.notify(if t.areas ~= nil then L("It lives around here.") .. (if t.note ~= nil then " " .. L(t.note) else "")
                elseif vague(t) then L("It is somewhere around here. Look for it.")
                elseif t.code ~= nil then L("It needs a code. The menu can show it.")
                elseif t.note ~= nil then L(t.note) else F("%s is right here.", t.name), { title = t.name })
        elseif target_age == 4 then
            log("the game shows the destination: " .. tostring(at_target()))
        elseif target_age > 4 and not at_target() then
            target = nil -- reached, or changed on the map
            local reached = has_pos and distance(t) < left_behind(t)
            if reached and tour ~= nil and tour.stops[tour.i] == t then
                tour.there = true
            elseif not reached then
                unshade("look")
            end
        end
    end
    follow_tour()
end)

vise.on_unload(function()
    parts.session.save()
    if parts.unsaved ~= nil then
        save_ticks()
    end
    if vise.native.available() then
        pcall(clear_target)
        for _, s in ipairs(shades) do
            pcall(wipe, s)
        end
        for _, id in ipairs(leaving) do
            pcall(PINS.remove, id)
        end
        pcall(mini_clear)
    end
    return PINS.sweep -- the PS5 version calls it until nothing is left
end)

log(string.format("loaded: %d spots in %d categories", total, #cats))
