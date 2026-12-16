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
local PAGES: { any } = require("completionist_lines")
local Draw, Input = UI.draw, UI.input

local ARRIVE = 12 -- metres

type Spot = { cat: any, id: string, x: number, y: number, z: number, name: string, dist: number,
    key: number?, stat: { number }?, both: boolean?, burnt: string?, note: string?, left: string?,
    code: string?, areas: { number }?,
    names: { number }?, nowhere: boolean? } -- names: what the game calls it; nowhere: no known place; areas: x, y, z, radius for each place an animal lives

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
        choices = { { "F3", "F3" }, { "F4", "F4" }, { "F6", "F6" }, { "F8", "F8" }, { "F9", "F9" }, { "F11", "F11" } } },
    { id = "pad", name = "Controller Shortcut", start = "down", hint = "Opens and closes this menu. Hold the stick in, then press the second button.",
        choices = { { "down", "R3 + Down" }, { "up", "R3 + Up" }, { "left", "R3 + Left" }, { "right", "R3 + Right" }, { "sticks", "L3 + R3" } } },
    { id = "hint", name = "Hint Level", start = 0, choices = { -- how far the circle reaches; 0: none
        { 150, "Very low: 150 m", "Hidden things only get a wide circle to search. Stuck? Press right on a spot in its list to see exactly where it is." },
        { 100, "Low: 100 m", "Hidden things only get a circle to search. Stuck? Press right on a spot in its list to see exactly where it is." },
        { 50, "Medium: 50 m", "Hidden things only get a small circle to search. Stuck? Press right on a spot in its list to see exactly where it is." },
        { 0, "High: exact spot", "Routes and distances lead to the exact spot." } } },
    { id = "alert", name = "Nearby Alerts", start = 100, hint = "Shows a message when you come this close to a collectible you have not found yet.",
        choices = { { 0, "Off", "No message when you pass a collectible you have not found yet." }, { 50, "50 m" }, { 100, "100 m" }, { 200, "200 m" } } },
    { id = "go_on", name = "Auto Next Destination", start = true, choices = {
        { true, "On", "When you find the spot you were sent to, the closest one of the same kind becomes your new destination." },
        { false, "Off", "When you find the spot you were sent to, the route ends. You pick the next one yourself." } } },
    { id = "tour", name = "Tour Length", start = 10, hint = "A tour leads you past the closest spots of one kind, one after the other. This is how many stops it has.",
        choices = { { 5, "5 stops" }, { 10, "10 stops" }, { 15, "15 stops" }, { 20, "20 stops" } } },
    { id = "shown", name = "Spots on the Map", start = 24, hint = "\"Show on map\" in a list draws circles on the game's map. This is how many, the closest first.",
        choices = { { 12, "12 spots" }, { 24, "24 spots" }, { 48, "48 spots" } } },
    { id = "size", name = "Circle Size", start = 60, hint = "How far the circles of tours and \"Show on map\" reach around a spot. The hint level has its own size.",
        choices = { { 30, "30 m" }, { 60, "60 m" }, { 100, "100 m" }, { 150, "150 m" } } },
}
local PS5 = (vise :: any).platform == "ps5"
if PS5 then
    table.remove(SETTINGS, 1) -- no keyboard
    for action, name in pairs({ accept = "\u{D7}", back = "O", alt = "Square", extra = "Triangle", tab_left = "L1", tab_right = "R1" }) do
        Input.bind(action, nil, nil, nil, name)
    end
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
end

local function choice(s: any): number
    for i, c in ipairs(s.choices) do
        if c[1] == set[s.id] then
            return i
        end
    end
    return 1
end

local function change(s: any, by: number)
    set[s.id] = s.choices[(choice(s) - 1 + by) % #s.choices + 1][1]
    if vise.storage.set("settings", set) ~= true then
        log("could not save the settings")
    end
    log("settings: " .. s.id .. " " .. tostring(set[s.id]))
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
    local cat = { id = c.id, name = c.name, one = c.one, hint = c.hint, spots = {} :: { Spot }, found = 0,
        live = c.live, done = c.done, more = c.more == true, areas = c.areas == true, kind = c.kind, base = c.base, keyed = false, burns = false, total = #c.spots, seen = nil :: number? }
    for i, s in ipairs(c.spots) do
        local a = s.areas
        local short = type(s[2]) == "string" -- no place of its own
        -- VISE allows 8 MB in all: a spot only gets the fields it needs, and its row goes.
        local spot: Spot = { cat = cat, id = s[1], x = if a then a[1] elseif short then 0 else s[2], y = if a then a[2] elseif short then 0 else s[3],
            z = if a then a[3] elseif short then 0 else s[4], name = (if short then s[2] else s[5]) or (c.one .. " " .. i), dist = 0 }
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
    local saved = vise.storage.get("ticked")
    if type(saved) == "string" then
        for id in string.gmatch(saved, "[^\n]+") do
            ticked[id] = true
        end
    end
    for id in pairs(ticked) do
        found[id] = true
    end
end

local function save_ticks()
    local ids = {}
    for id in pairs(ticked) do
        table.insert(ids, id)
    end
    table.sort(ids)
    if vise.storage.set("ticked", table.concat(ids, "\n")) ~= true then
        log("could not save the found list")
    elseif vise.storage.get("found") ~= nil then
        vise.storage.remove("found")
    end
end

-- Everything in one list, the closest first.
local CLOSEST = 60
local near_cat: any = { id = "near", name = "Closest To You", one = "Spot", spots = {}, found = 0, total = 0 }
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
        local n = 0
        for _, s in ipairs(cat.spots) do
            if found[s.id] then
                n += 1
            end
        end
        -- the game's own count wins where it has one
        cat.found = cat.seen or n
    end
end
recount()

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

-- Below the high hint level, the menu works with a circle (set.hint metres) for hidden things. The spot is somewhere in it, never in the middle.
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
        return "here"
    elseif vague(s) then
        if d < set.hint then
            return "around here"
        end
        d = math.floor(d / 50 + 0.5) * 50
    end
    local far = if d < 1000 then string.format("%d m", math.floor(d + 0.5)) else string.format("%.1f km", d / 1000)
    local x, y = place(s)
    local turn = math.floor(math.atan2(y - py, x - px) / (math.pi / 4) + 0.5) % 8
    return far .. " " .. COMPASS[turn + 1]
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
    recount()
end

-- The Progress pages ------------------------------------------------------------------------
-- Every count and percentage comes from the game's own statistics (read only).

local overall: number? = nil

-- line.part: 0 to 1 for the bar. line.value: the text. line.done: nothing left to do.
local function read_line(l: any)
    if l.set ~= nil then
        local c = l.set.choices[choice(l.set)]
        l.value, l.hint = c[2], c[3] or l.set.hint
        return
    end
    local pct = if l.pct ~= nil then stat("totalprogressmade", l.pct) else nil
    local n = if l.stat ~= nil then stat(l.stat[1], l.stat[2], l.stat[3]) else nil
    local cat, of = if l.cat ~= nil then by_id[l.cat] else nil, l.of
    if l.pct == nil and l.stat == nil and cat ~= nil then
        n, of = cat.found, cat.total
    elseif n == nil and pct ~= nil and of ~= nil then
        n = math.floor(pct * of / 100 + 0.5)
    elseif n == nil and l.pct == nil then
        n = 0 -- a count the game has not started yet
    end
    local part = if pct ~= nil then pct / 100 elseif n ~= nil and of ~= nil then n / of else 0
    l.part = math.clamp(part, 0, 1)
    l.done = part >= 0.9999
    if n == nil or of == nil then
        l.value = if pct ~= nil then string.format("%.0f%%", pct) else "-"
    elseif l.money then
        l.value = if l.done then "Done" else string.format("$%dk / $%dk", math.floor(n / 1000), of / 1000)
    else
        l.value = string.format("%d / %d", n, of)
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
    local lines = {}
    for _, s in ipairs(SETTINGS) do
        table.insert(lines, { name = s.name, hint = s.hint, set = s })
    end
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
end

-- Shaded areas on the game's map ------------------------------------------------------------

local AREA_STYLE = 0xDE4F6F5C -- the game's own purple search area
local MOST_AREAS = 96 -- on the map at once; the oldest go first
type Shade = { key: string, name: string, at: { number }, ids: { number }, cat: any, spots: { Spot }? }
local shades: { Shade } = {}

local function shade_index(key: string): number?
    for i, s in ipairs(shades) do
        if s.key == key then
            return i
        end
    end
    return nil
end

local function wipe(s: Shade)
    for _, id in ipairs(s.ids) do
        GameUI.remove_blip(id)
    end
    table.clear(s.ids)
end

local function paint(s: Shade)
    for i = 1, #s.at, 4 do
        local ok, id = pcall(vise.native.call, "MAP::BLIP_ADD_FOR_RADIUS", "u32,v3,f32,b->i32", AREA_STYLE,
            s.at[i], s.at[i + 1], s.at[i + 2], s.at[i + 3], false)
        if ok and type(id) == "number" and id ~= 0 then
            table.insert(s.ids, id)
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

local function shade(key: string, name: string, at: { number }, cat: any, spots: { Spot }?)
    unshade(key)
    local s: Shade = { key = key, name = name, at = at, ids = {}, cat = cat, spots = spots }
    local n = #at / 4
    for _, o in ipairs(shades) do
        n += #o.at / 4
    end
    while n > MOST_AREAS and #shades > 0 do
        n -= #shades[1].at / 4
        unshade(shades[1].key)
    end
    paint(s)
    table.insert(shades, s)
    log(string.format("%s: %d of %d areas on the map", key, #s.ids, #at / 4))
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
        UI.notify("The game did not take the destination.", { title = "CompletionistVI" })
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
        UI.notify("Next: " .. n.name .. ", " .. where(n) .. ".", { title = s.name .. " done" })
    end
end

-- The closest spots of a list still to find.
local function shade_list(cat: any)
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
        shade("list-" .. cat.id, cat.name, at, cat, spots)
    else
        unshade("list-" .. cat.id)
    end
end

-- Loading a save takes our areas away: put them back. Found spots lose theirs.
local function keep_shades()
    for _, s in ipairs(table.clone(shades)) do
        local redo = false
        for _, p in ipairs(s.spots or {}) do
            redo = redo or found[p.id] == true
        end
        if redo and s.key == "look" then
            unshade("look")
        elseif redo then
            shade_list(s.cat)
        elseif s.ids[1] ~= nil then
            local ok, x, y = pcall(vise.native.call, "MAP::GET_BLIP_COORDS", "i32->v3", s.ids[1])
            if ok and x == 0 and y == 0 then
                wipe(s)
                paint(s)
            end
        else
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
        UI.notify("That was the last stop.", { title = t.cat.name })
        log("tour finished")
        end_tour()
        return
    end
    t.there = false
    local at = {}
    for i = t.i, #t.stops do
        local p = t.stops[i]
        local x, y = place(p)
        for _, v in ipairs({ x, y, p.z, if vague(p) then set.hint else set.size }) do
            table.insert(at, v)
        end
    end
    shade("tour", t.cat.name, at, t.cat)
    set_target(s)
    if target ~= s then
        end_tour()
        return
    end
    UI.notify(string.format("Stop %d of %d: %s", t.i, #t.stops, s.name), { title = t.cat.name })
end

local function start_tour(cat: any)
    local stops = plan_tour(cat)
    if #stops == 0 then
        UI.notify("Nothing here has a place to go to.", { title = cat.name })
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

-- The hint level has changed, or one spot (s) was shown or hidden again: everything on the map follows.
local function hints_changed(s: Spot?)
    for _, a in ipairs(table.clone(shades)) do
        if string.sub(a.key, 1, 5) == "list-" and (s == nil or s.cat == a.cat) then
            shade_list(a.cat)
        end
    end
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

-- Nearby alerts -----------------------------------------------------------------------------

local ALERT_CATS = { "waink", "card", "doubloon", "ocio", "watch", "playlist", "style", "book", "flamingo", "underwater", "tag", "mural", "art", "kirk", "wyman" }
local ALERT_PAUSE = 15 -- seconds between two alerts
local told: { [string]: boolean } = {}
local alert_age = 0

local function near_alert(menu_open: boolean)
    alert_age += 1 -- called twice a second
    if set.alert == 0 or menu_open or not has_pos or alert_age < ALERT_PAUSE * 2 then
        return
    end
    local best, best_d, best_cat = nil :: Spot?, set.alert, nil :: any
    for _, id in ipairs(ALERT_CATS) do
        local cat = by_id[id]
        for _, s in ipairs(if cat ~= nil then cat.spots else {}) do
            local dx, dy = s.x - px, s.y - py
            if dx < best_d and dx > -best_d and dy < best_d and dy > -best_d and not found[s.id] and not told[s.id] and s ~= target then
                local d = math.sqrt(dx * dx + dy * dy)
                if d < best_d then
                    best, best_d, best_cat = s, d, cat
                end
            end
        end
    end
    if best ~= nil then
        told[best.id] = true
        alert_age = 0
        UI.notify(if vague(best) then best.name .. " is close. Look around." else best.name .. ", " .. where(best), { title = best_cat.name })
        log("nearby: " .. best.id)
    end
end

-- The menu -------------------------------------------------------------------------------

local X, Y, W = 48, 44, 620
local ROW_H = 58
local HEAD_H = 128
local ROWS = 12
local SPOT_ROWS = 10 -- in a list: leaves room for the notes, and for what VISE can draw in a frame
local H = HEAD_H + ROW_H * ROWS + 148
local PAD = 28

local C = {
    panel = { 24, 18, 38, 0.95 },
    head = { 72, 30, 92, 0.95 },
    pink = { 255, 92, 158, 1 },
    teal = { 64, 220, 200, 1 },
    gold = { 255, 206, 84, 1 },
    text = { 246, 240, 250, 1 },
    soft = { 176, 164, 190, 1 },
    ink = { 28, 18, 40, 1 },
    track = { 255, 255, 255, 0.12 },
    line = { 255, 255, 255, 0.07 },
}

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
        Draw.rect(x, y, w, top + h + 16, C.panel)
        Draw.rect(x, y, 6, top + h + 16, C.pink)
        if m.title ~= "" then
            Draw.text(m.title, x + 26, y + 14, { size = 22, color = C.pink, face = "bold", max_width = w - 48 })
        end
        Draw.text(m.body, x + 26, y + top, { size = 24, color = C.text, wrap = w - 48 })
        Draw.set_alpha(1)
    end)
end
local DPAD = { left = "Left:", right = "right" } -- arrow keys, or the D-pad
local FILTERS = { "To find", "Found", "All" }

local open_cat: any = nil
local filter = 1
local page_i, line_i, spot_i, top_row = 1, 1, 1, 1
local list: { Spot } = {}
local age = 0
local near_line: any, near_text = nil, "" -- the closest spot of the line picked

local function build_list()
    table.clear(list)
    for _, s in ipairs(open_cat.spots) do
        local got = found[s.id] == true
        if filter == 3 or got == (filter == 2) then
            s.dist = distance(s)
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
    spot_i = math.clamp(spot_i, 1, math.max(1, #list))
end

local function keep_in_view(i: number, n: number)
    top_row = math.clamp(top_row, math.max(1, i - SPOT_ROWS + 1), i)
    top_row = math.clamp(top_row, 1, math.max(1, n - SPOT_ROWS + 1))
end

function screen._opened(self: any)
    self.is_open = true
    age = 0
    read_player()
    read_pages()
    sort_next()
    line_i = math.min(line_i, #PAGES[page_i].lines)
    if open_cat ~= nil then
        build_list()
    end
end

function screen._closed(self: any)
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

function screen.update(_self: any, dt: number): boolean
    age += dt
    if open_cat == nil then
        local lines = PAGES[page_i].lines
        line_i = step(line_i, #lines)
        local line = lines[line_i]
        local cat = by_id[line.cat or ""]
        if line.set ~= nil and (Input.pressed("accept") or Input.pressed("right") or Input.pressed("left")) then
            change(line.set, if Input.pressed("left") then -1 else 1)
            read_line(line)
            if line.set.id == "hint" then
                hints_changed(nil)
            end
        elseif Input.pressed("tab_left") or Input.pressed("tab_right") then
            page_i = (page_i - 1 + (if Input.pressed("tab_right") then 1 else -1)) % #PAGES + 1
            line_i = 1
            if PAGES[page_i] == next_page then
                sort_next()
            end
        elseif Input.pressed("accept") and line.page ~= nil then
            for i, p in ipairs(PAGES) do
                if p.name == line.page then
                    page_i, line_i = i, 1
                end
            end
        elseif Input.pressed("accept") and cat ~= nil then
            open_cat = cat
            spot_i, top_row = 1, 1
            build_list()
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
            return false
        end
        return true
    end
    spot_i = step(spot_i, #list)
    local s = list[spot_i]
    if Input.pressed("back") then
        open_cat = nil
        top_row = 1
        return true
    elseif Input.pressed("tab_left") or Input.pressed("tab_right") then
        filter = (filter - 1 + (if Input.pressed("tab_right") then 1 else -1)) % #FILTERS + 1
        spot_i, top_row = 1, 1
        build_list()
    elseif Input.pressed("extra") then
        if not open_cat.areas then
            go_nearest(open_cat)
        elseif s ~= nil and target == s then
            clear_target()
        elseif s ~= nil then
            distance(s)
            set_target(s)
        end
    elseif Input.pressed("left") and not open_cat.areas and open_cat ~= near_cat then
        if not unshade("list-" .. open_cat.id) then
            shade_list(open_cat)
        end
    elseif s ~= nil and Input.pressed("right") and (s.code ~= nil or (set.hint > 0 and s.cat.hidden and not found[s.id])) then
        revealed[s.id] = if revealed[s.id] then nil else true
        hints_changed(s)
    elseif s ~= nil and s.areas ~= nil and Input.pressed("accept") then
        if not unshade(s.id) then
            shade(s.id, s.name, s.areas, s.cat)
        end
    elseif s ~= nil and Input.pressed("accept") then
        if s.nowhere then
            return true
        elseif going(s) then
            drop_target()
        else
            set_target(s)
        end
    elseif s ~= nil and Input.pressed("alt") then
        set_found(s, not found[s.id])
        if going(s) then
            drop_target()
        end
        if here == s then
            here = nil
        end
        build_list()
    end
    keep_in_view(spot_i, #list)
    return true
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

local function bar(x: number, y: number, w: number, part: number, full: boolean)
    Draw.rect(x, y, w, 4, C.track)
    if part > 0 then
        Draw.rect(x, y, math.max(3, w * math.min(1, part)), 4, if full then C.teal else C.pink)
    end
end

local function star(x: number, y: number, size: number, c: any)
    if not Draw.icon("star", x, y, size, size, c) then
        Draw.rect(x + size * 0.2, y + size * 0.2, size * 0.6, size * 0.6, c, 45)
    end
end

-- part: how full the row's bar is (nil: no bar).
local function row(n: number, label: string, value: string, on: boolean, mark: boolean, dim: boolean, part: number?, starred: boolean?)
    local y = Y + HEAD_H + (n - 1) * ROW_H
    if on then
        Draw.rect(X, y, W, ROW_H, C.pink)
    end
    local colour = if on then C.ink elseif dim then C.soft else C.text
    local tx = X + PAD
    if mark then
        Draw.shape("circle", tx, y + ROW_H / 2 - 6, 12, 12, if on then C.ink else C.teal)
        tx += 24
    end
    local up = if part ~= nil then 6 else 0
    if part ~= nil then
        if starred then
            star(X + PAD - 4, y + 12, 26, if on then C.ink else C.gold)
        end
        tx += 32
        local bx, bw = X + PAD + 32, W - PAD * 2 - 32
        Draw.rect(bx, y + ROW_H - 12, bw, 4, if on then { 28, 18, 40, 0.3 } else C.track)
        if part > 0 then
            Draw.rect(bx, y + ROW_H - 12, math.max(3, bw * part), 4, if on then C.ink elseif part >= 0.9999 then C.teal else C.pink)
        end
    end
    Draw.text(value, X + W - PAD, y + 17 - up, { size = 22, color = if on then C.ink else C.soft, align = "right" })
    Draw.text(label, tx, y + 15 - up, { size = 25, color = colour, max_width = W - PAD * 2 - 190 - (tx - X - PAD) })
end

-- A button's name; on PS5 its symbol. Returns the width. Outlines are a shape with a smaller one on top: the game
-- draws a limited number of pieces.
local function button_name(action: string, x: number, y: number): number
    local name = Input.name(action)
    if PS5 and name == "Square" then
        Draw.rect(x, y + 4, 16, 16, C.pink)
        Draw.rect(x + 2.5, y + 6.5, 11, 11, C.panel)
        return 16
    elseif PS5 and name == "Triangle" then
        Draw.shape("tri_down", x - 2, y - 3, 22, 30, C.pink, 180)
        Draw.shape("tri_down", x + 3, y + 5, 12, 16, C.panel, 180)
        return 18
    end
    if PS5 and action == "accept" then
        return Draw.text(name, x, y - 5, { size = 30, color = C.pink, face = "bold" }) -- a small sign in this font
    end
    return Draw.text(name, x, y, { size = 20, color = C.pink, face = "bold" })
end

local function hints(a: { { string } })
    local x = X + PAD
    local y = Y + H - 40
    for _, h in ipairs(a) do
        local w = button_name(h[1], x, y)
        local w2 = Draw.text(h[2], x + w + 7, y, { size = 20, color = C.text })
        x += w + w2 + 26
    end
end

function screen.draw(_self: any, _top: boolean)
    Draw.set_alpha(math.min(1, age / 0.12))
    Draw.rect(X, Y, W, H, C.panel)
    Draw.rect(X, Y, W, HEAD_H - 10, C.head)
    Draw.rect(X, Y, 6, HEAD_H - 10, C.pink)
    local cat = open_cat
    local title, right, part
    if cat ~= nil then
        title, right, part = cat.name, string.format("%d / %d", cat.found, cat.total), cat.found / cat.total
    else
        title = PAGES[page_i].name
        right = if overall ~= nil then string.format("%.1f%%", overall) else "-"
        part = (overall or 0) / 100
    end
    Draw.text(string.upper(title), X + PAD, Y + 22, { size = 44, color = C.text, face = "condensed" })
    Draw.text(right, X + W - PAD, Y + 34, { size = 26, color = C.teal, align = "right", face = "bold" })
    bar(X + PAD, Y + 92, W - PAD * 2, part, part >= 0.9999)

    local foot = Y + HEAD_H + ROWS * ROW_H + 12
    if cat == nil then
        local lines = PAGES[page_i].lines
        for i, l in ipairs(lines) do
            row(i, l.name, l.value or "-", i == line_i, target ~= nil and target.cat.id == l.cat, l.done == true, if l.set ~= nil then nil else l.part or 0, l.pct ~= nil)
        end
        local l = lines[line_i]
        if l.pct ~= nil then
            star(X + PAD - 4, foot - 1, 24, C.gold)
        end
        Draw.text(l.hint, X + PAD + 28, foot, { size = 20, color = C.soft, wrap = W - PAD * 2 - 80 })
        local c = by_id[l.cat or ""]
        if c ~= nil then
            if near_line ~= l then
                near_line, near_text = l, ""
                local s = nearest(c)
                if s ~= nil and has_pos then
                    near_text = "Closest: " .. s.name .. ", " .. where(s)
                end
            end
            Draw.text(near_text, X + PAD + 28, Y + H - 76, { size = 20, color = C.text, max_width = W - PAD * 2 - 28 })
        end
        Draw.text(string.format("%d/%d", page_i, #PAGES), X + W - PAD, foot, { size = 20, color = C.soft, align = "right" })
        if l.set ~= nil then
            hints({ { "accept", "Change" }, { "tab_right", "Page" }, { "back", "Close" } })
        elseif l.page ~= nil then
            hints({ { "accept", "Open" }, { "tab_right", "Page" }, { "back", "Close" } })
        elseif l.cat ~= nil then
            local h = { { "accept", "Open" } }
            if near_text ~= "" then
                table.insert(h, { "extra", "Nearest" })
            end
            if target ~= nil or tour ~= nil or looked_for() ~= nil then
                table.insert(h, { "alt", "Clear" })
            elseif near_text ~= "" and not c.areas and c ~= near_cat then
                table.insert(h, { "alt", "Tour" })
            end
            table.insert(h, { "tab_right", "Page" })
            table.insert(h, { "back", "Close" })
            hints(h)
        else
            hints({ { "tab_right", "Page" }, { "back", "Close" } })
        end
        return
    end
    foot = Y + HEAD_H + SPOT_ROWS * ROW_H + 12
    for n = 1, math.min(SPOT_ROWS, #list) do
        local i = top_row + n - 1
        local s = list[i]
        if s ~= nil then
            row(n, s.name, where(s), i == spot_i, going(s) or (s.areas ~= nil and shade_index(s.id) ~= nil), found[s.id] == true)
        end
    end
    if #list == 0 then
        Draw.text(if filter == 1 then "All found." else "Nothing here yet.", X + PAD, Y + HEAD_H + 20, { size = 25, color = C.soft })
    end
    if #list > SPOT_ROWS then
        local track = SPOT_ROWS * ROW_H
        local h = math.max(30, track * SPOT_ROWS / #list)
        Draw.rect(X + W - 5, Y + HEAD_H + (track - h) * (top_row - 1) / (#list - SPOT_ROWS), 5, h, C.track)
    end
    Draw.text(string.format("%s %s  %s", Input.name("tab_left") .. " " .. Input.name("tab_right"), FILTERS[filter],
        if #list > 0 then string.format("%d of %d", spot_i, #list) else ""), X + PAD, Y + H - 80, { size = 20, color = C.soft })
    if not cat.areas and cat ~= near_cat and placed(cat) then
        Draw.text(DPAD.left .. (if shade_index("list-" .. cat.id) ~= nil then " Off the map" else " Show on map"), X + W - PAD, Y + H - 80,
            { size = 20, color = C.soft, align = "right" })
    end
    local s = list[spot_i]
    if s ~= nil then
        local note = s.note or ""
        if s.left ~= nil and not found[s.id] then
            note ..= " " .. s.left
        end
        if s.code ~= nil then
            note ..= (if note ~= "" then " " else "") .. (if revealed[s.id] then (if string.find(s.code, ",") then "Codes: " else "Code: ") .. s.code else "Press " .. DPAD.right .. " to show the code.")
        end
        if cat == near_cat then
            note = s.cat.name .. (if note ~= "" then ". " else "") .. note
        end
        if vague(s) then
            note = (if cat == near_cat then s.cat.name .. ". " else "") .. "It is somewhere in a circle of " .. set.hint .. " m. Press " .. DPAD.right .. " to show the exact spot."
        end
        if note ~= "" then
            Draw.text(note, X + PAD, foot, { size = 20, color = C.text, wrap = W - PAD * 2 })
        end
    end
    if cat.areas then
        hints({ { "accept", if s ~= nil and shade_index(s.id) ~= nil then "Hide areas" else "Show areas" },
            { "extra", if s ~= nil and target == s then "Clear" else "Route" }, { "alt", "Found" }, { "back", "Back" } })
        return
    end
    if s ~= nil and s.nowhere then
        hints({ { "alt", if found[s.id] then "Not found" else "Found" }, { "back", "Back" } })
        return
    end
    hints({ { "accept", if going(s) then "Clear" else "Route" },
        { "alt", if s ~= nil and found[s.id] then "Not found" else "Found" }, { "extra", "Nearest" }, { "back", "Back" } })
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
local said: { [string]: boolean } = {}
local function held(button: string): boolean
    for _, name in ipairs(GAME_BUTTONS[button] or {}) do
        local ok, on = pcall(Draw.native_call, "PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, vise.joaat(name))
        if ok and on == true then
            if not said[name] then
                said[name] = true
                log(button .. " is read as " .. name)
            end
            return true
        end
    end
    return vise.input.pad_is_down(button :: any)
end

local combo_was = false
local function pad_shortcut()
    local down = true
    for _, b in ipairs(PADS[set.pad]) do
        if not held(b) then
            down = false
            break
        end
    end
    if down and not combo_was then
        Input.set_device("pad")
        UI.toggle_open(screen)
    end
    combo_was = down
end

-- The tick --------------------------------------------------------------------------------

local check, shade_check = 0, 0
vise.on_tick(function(dt: number)
    if vise.native.available() then
        pad_shortcut()
    end
    UI.tick(dt)
    if not PS5 and Input.combo("completionist-" .. set.key, set.key, nil) then
        UI.toggle_open(screen)
    end
    if not vise.native.available() then
        return
    end
    GameUI.update()
    check += dt
    if check < 0.5 then
        return
    end
    check = 0
    read_player()
    sync_next(if target ~= nil then target.cat elseif tour ~= nil then tour.cat elseif here ~= nil then here.cat else nil)
    go_on()
    near_line = nil
    near_alert(screen.is_open)
    shade_check += 1
    if shade_check >= 10 then
        shade_check = 0
        keep_shades()
    end
    if screen.is_open then
        read_pages()
    end
    local t = target
    if t ~= nil then
        target_age += 1
        if has_pos and distance(t) < (if vague(t) then set.hint else ARRIVE) then
            clear_target()
            told[t.id] = true -- no "nearby" message for it as well
            if tour ~= nil and tour.stops[tour.i] == t then
                tour.there = true
            end
            UI.notify(if t.areas ~= nil then "It lives around here." .. (if t.note ~= nil then " " .. t.note else "")
                elseif vague(t) then "It is somewhere around here. Look for it."
                elseif t.code ~= nil then "It needs a code. The menu can show it."
                elseif t.note ~= nil then t.note else t.name .. " is right here.", { title = t.name })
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
    if vise.native.available() then
        pcall(clear_target)
        for _, s in ipairs(shades) do
            pcall(wipe, s)
        end
    end
end)

log(string.format("loaded: %d spots in %d categories", total, #cats))
