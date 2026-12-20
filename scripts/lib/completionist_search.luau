--!strict
-- Search for CompletionistVI: finds any spot by its name. What is typed goes through the UI kit's keyboard (a controller
-- picks letters, a real keyboard just types); it is drawn here, in the menu's own look, with the first matches under it.

local UI: any = require("ui_kit")
local LOOK: any = require("completionist_look")
local Draw, Input = UI.draw, UI.input
local C = LOOK.colours

local search = {}

local LEAST = 2 -- letters, before it looks
local KEEP = 60 -- matches kept of those to find, and of the found ones
local A_TICK = 350 -- spots looked at in one tick: VISE stops a script that does too much at once

-- The menu's side (set by search.use): L, F, log, lists (all of them), found, vague, distance, where, fold, capitals, hints, box
-- (x, y, w, h of the menu), screen, show (opens the list of matches).
local host: any = nil

search.cat = { id = "search", name = "Search", one = "Spot", spots = {}, found = 0, total = 0, mixed = true, more = true, rank = {} } :: any
search.query = ""
search.typing = false
search.wanted = false -- the matches are to be shown as soon as the search is through

-- Letters as they are typed: small, without their marks.
local BASE: { [string]: string } = {}
for base, all in pairs({ a = "àáâãäåÀÁÂÃÄÅ", c = "çÇ", e = "èéêëÈÉÊË", i = "ìíîïÌÍÎÏ", n = "ñÑ", o = "òóôõöÒÓÔÕÖ", u = "ùúûüÙÚÛÜ" }) do
    for letter in string.gmatch(all, "[\xC2-\xDF][\x80-\xBF]") do
        BASE[letter] = base
    end
end
function search.plain(s: string): string
    if string.find(s, "\xC3", 1, true) ~= nil then
        s = string.gsub(s, "\xC3[\x80-\xBF]", BASE)
    end
    return string.lower(s)
end

local list_i, at = 0, 1 -- the next spot to look at: its list (0: not looking) and where it is in there
local words: { string } = {}
local whole = ""
local kinds: { [any]: string } = {} -- a list's own name, as it is searched
local met: { [string]: boolean } = {} -- matches: some spots are in two lists
local best: { { any } }, ranks: { { number } } = { {}, {} }, { {}, {} } -- to find, found
local seen_all = 0

local function has_all(text: string): boolean
    for _, w in ipairs(words) do
        if string.find(text, w, 1, true) == nil then
            return false
        end
    end
    return true
end

-- 1: its name starts with what was typed. 2: all the words are in its name. 3: ... or in the name of its list.
-- 4: ... or in the note about it, unless the hint area hides that.
local function rank_of(s: any): number?
    local name = search.plain(s.name)
    if string.sub(name, 1, #whole) == whole then
        return 1
    elseif has_all(name) then
        return 2
    end
    local kind = kinds[s.cat]
    if kind == nil then
        kind = search.plain(host.L(s.cat.name) .. " " .. host.L(s.cat.one))
        kinds[s.cat] = kind
    end
    name ..= " " .. kind
    if has_all(name) then
        return 3
    end
    if type(s.note) == "string" and not host.vague(s) and has_all(name .. " " .. search.plain(host.fold(host.L(s.note)))) then
        return 4
    end
    return nil
end

function search.start(text: string)
    local cleaned = string.gsub(string.gsub(search.plain(text), "^%s+", ""), "%s+$", "")
    search.query, whole = text, cleaned
    table.clear(words)
    for w in string.gmatch(cleaned, "%S+") do
        table.insert(words, w)
    end
    best, ranks, seen_all = { {}, {} }, { {}, {} }, 0
    table.clear(met)
    search.done = false
    if #cleaned < LEAST then
        list_i, search.done = 0, true
        search.cat.spots, search.cat.rank = {}, {}
        search.cat.found, search.cat.total = 0, 0
        return
    end
    list_i, at = 1, 1
end
search.done = true

-- The ones of the matches that are found by now.
function search.count()
    local n = 0
    for _, s in ipairs(search.cat.spots) do
        n += if host.found[s.id] then 1 else 0
    end
    search.cat.found = n
end

-- The next few spots. The matches are put together when the last one was looked at.
function search.step()
    if list_i == 0 then
        return
    end
    local found = host.found
    for _ = 1, A_TICK do
        while host.lists[list_i] ~= nil and at > #host.lists[list_i].spots do
            list_i, at = list_i + 1, 1
        end
        if host.lists[list_i] == nil then
            list_i = 0
            break
        end
        local s = host.lists[list_i].spots[at]
        at += 1
        local rank = rank_of(s)
        if rank ~= nil and not met[s.id] then
            met[s.id] = true
            seen_all += 1
            local which = if found[s.id] then 2 else 1
            local a, r = best[which], ranks[which]
            local d = rank * 1e7 + math.min(host.distance(s), 9e6)
            local n = #a
            if n < KEEP or d < r[n] then
                local k = n + 1
                while k > 1 and r[k - 1] > d do
                    k -= 1
                end
                table.insert(a, k, s)
                table.insert(r, k, d)
                a[KEEP + 1], r[KEEP + 1] = nil, nil
            end
        end
    end
    if list_i ~= 0 then
        return
    end
    local cat = search.cat
    local all, rank = {}, {}
    for which = 1, 2 do
        for k, s in ipairs(best[which]) do
            table.insert(all, s)
            rank[s.id] = ranks[which][k] // 1e7
        end
    end
    cat.spots, cat.rank, cat.found, cat.total = all, rank, #best[2], #all
    cat.placed = nil -- do any of these have a place? Asked anew
    search.matches = seen_all
    search.done = true
    host.log(string.format("search \"%s\": %d match", whole, seen_all))
end
search.matches = 0

-- The matches to show while typing: the best ones, those to find first when they match equally well.
local function first(n: number): { any }
    local a = table.clone(search.cat.spots)
    local rank = search.cat.rank
    local out = {}
    for want = 1, 4 do
        for _, s in ipairs(a) do
            if rank[s.id] == want and #out < n then
                table.insert(out, s)
            end
        end
    end
    return out
end

local KEY_W, KEY_H, GAP = 54, 48, 4.8

local function draw(kb: any)
    local x, y, w, h = host.box.x, host.box.y, host.box.w, host.box.h
    local pad = 28
    local L = host.L
    LOOK.panel(x, y, w, h, 142)
    LOOK.icon("search", x + pad, y + 22, 34, C.accent)
    Draw.text(host.capitals(L("Search")), x + pad + 46, y + 16, { size = 38, color = C.text, face = "condensed" })
    local shown: string = if kb.value == "" then L("A name, or part of it") else kb.value
    local tw = Draw.text(shown, x + pad + 4, y + 88, { size = 28, color = if kb.value == "" then C.soft else C.text, max_width = w - pad * 2 - 20 })
    if kb.t % 1 < 0.6 then
        Draw.rect(x + pad + (if kb.value == "" then 0 else tw + 7), y + 86, 3, 34, C.accent)
    end
    Draw.rect(x + pad, y + 124, w - pad * 2, 3, C.accent)
    local top = y + 160
    for r, row in ipairs(kb.rows) do
        for c, k in ipairs(row) do
            local kx = x + pad + k.u0 * (KEY_W + GAP)
            local kw = k.u * KEY_W + (k.u - 1) * GAP
            local on = r == kb.row and c == kb.col
            if on then
                LOOK.pill(kx, top, kw, KEY_H, C.accent)
            end
            local text = k.text
            if #k.id == 1 then
                text = string.upper(text)
            end
            Draw.text(text, kx + kw / 2, top + 11, { size = if #k.id == 1 then 24 else 20, align = "center",
                color = if on then C.ink elseif #k.id == 1 then C.text else C.soft, max_width = kw - 8 })
        end
        top += KEY_H + GAP
    end
    top += 12
    Draw.rect(x + pad, top, w - pad * 2, 1, C.line)
    top += 14
    local typed = #string.gsub(kb.value, "%s", "")
    if typed < LEAST then
        Draw.text(L("Type at least two letters."), x + pad, top, { size = 22, color = C.soft })
    elseif search.done and #search.cat.spots == 0 then
        Draw.text(L("Nothing found."), x + pad, top, { size = 22, color = C.soft })
    else
        for _, s in ipairs(first(5)) do
            local got = host.found[s.id] == true
            LOOK.icon(if got then "check" else s.cat.id, x + pad, top, 28, if got then C.good else C.accent)
            local vw = Draw.text(host.where(s), x + w - pad, top + 3, { size = 20, color = C.soft, align = "right" })
            Draw.text(host.fold(s.name), x + pad + 40, top + 1, { size = 23, color = if got then C.soft else C.text, max_width = w - pad * 2 - 52 - vw })
            top += 42
        end
        if search.matches > 5 then
            Draw.text(host.F("%d matches", search.matches), x + pad, top + 4, { size = 20, color = C.soft })
        end
    end
    if Input.device() == "pad" then
        host.hints({ { "accept", "Type" }, { "alt", "Delete" }, { "extra", "Show" }, { "back", "Back" } })
    else
        host.hints({ { "accept", "Show" }, { "back", "Delete" } })
    end
end

local open_kb: any = nil
-- Is the player typing on a real keyboard right now?
function search.by_keyboard(): boolean
    return open_kb ~= nil and open_kb.quiet > 0
end

-- Opens the keyboard over the menu.
function search.open()
    local cat = search.cat
    local was = { search.query, cat.spots, cat.rank, cat.found, cat.total, search.matches }
    local finished = false
    local kb = UI.keyboard({ title = "Search", value = search.query, max = 24, on_done = function(text: string)
        if text ~= search.query then
            search.start(text)
        end
        search.wanted = #string.gsub(search.query, "%s", "") >= LEAST -- the menu shows the matches once all are in
        finished = search.wanted
    end })
    kb.parent = host.screen -- the menu's shortcut closes both
    for _, row in ipairs(kb.rows) do
        for i = #row, 1, -1 do
            local k = row[i]
            if k.id == "shift" then
                table.remove(row, i) -- big and small letters are the same here
            elseif #k.id > 1 then
                k.text = host.L(k.text)
                k.u = if k.id == "space" then 6 else 2
            end
        end
    end
    local last = kb.rows[#kb.rows]
    local u0 = 0
    for _, k in ipairs(last) do
        k.u0 = u0
        u0 += k.u
    end
    if kb.value ~= "" then
        search.start(kb.value) -- what is found may have changed
    end
    local update = kb.update
    open_kb = kb
    kb.update = function(self: any, dt: number): boolean
        local inp = vise.input :: any
        if not (self.quiet > 0) and inp.just_pressed ~= nil then -- Shift and such are controller buttons for the game too
            for _, k in ipairs({ "SHIFT", "CTRL", "ALT", "TAB", "CAPS" }) do
                local ok, down = pcall(inp.is_down, k)
                if ok and down == true then
                    self.quiet = 0.3
                end
            end
        end
        -- Backspace in an empty field goes back.
        if self.value == "" and inp.just_pressed ~= nil and not (self.held_at_open or {}).BACK then
            local ok, hit = pcall(inp.just_pressed, "BACK")
            if ok and hit == true and self.held_at_open ~= nil then
                return false
            end
        end
        local keep = update(self, dt)
        if self.value ~= search.query then
            search.start(self.value)
        end
        search.step()
        return keep
    end
    kb.draw = draw
    local opened, closed = kb._opened, kb._closed
    kb._opened = function(self: any)
        search.typing = true
        if opened ~= nil then
            opened(self)
        end
    end
    kb._closed = function(self: any)
        search.typing, open_kb = false, nil
        if not finished then -- left without a search: the one before stays, its list may be open
            search.query, cat.spots, cat.rank, cat.found, cat.total, search.matches = table.unpack(was, 1, 6)
            list_i, search.done = 0, true
        end
        if closed ~= nil then
            closed(self)
        end
    end
    UI.focus(kb)
end

function search.use(menu: any)
    host = menu
end

return search
