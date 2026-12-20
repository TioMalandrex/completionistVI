--!strict
-- Sessions for CompletionistVI: what went up since the game was started, how long that took, and the sessions before.
-- A session is kept once it lasted a minute and something went up in it.

local session = {}

local PAST = 20 -- sessions kept
local GOES_ON = 900 -- seconds: started again this soon after the last one, it is the same session
local SAVE_EVERY = 60
local JUMP, MANY = 2, 30 -- percent, spots: nobody does that between two looks, another save was loaded

type Gains = { [string]: number }
type Record = { ended: number, played: number, spots: number, from: number, to: number, gains: Gains }

-- The menu's side (set by session.use): L, F, log, keep (saves a text), now (the real time in seconds, or nil), tracked (the counts: key, line).
local host: any = nil
local LOOK: any = require("completionist_look")

local brought = false -- ticks came from the other copy of the mod since the last look
local wait = 0 -- seconds until the lists of another save are read
local past: { Record } = {}
local before: Record? = nil -- the part of this session from before the mod was started again
local base: Gains? = nil -- the counts when this session began
local last: Gains = {}
local base_pct, last_pct = 0, 0
local base_spots, last_spots = 0, 0
local played, saved_at = 0, 0

-- most: how many counts are kept, the biggest ones. The page only names a few of an old session.
local function write(r: Record, most: number): string
    local up = {}
    for k, n in pairs(r.gains) do
        if n > 0 then
            table.insert(up, { k = k, n = n })
        end
    end
    table.sort(up, function(a, b)
        return if a.n == b.n then a.k < b.k else a.n > b.n
    end)
    local out = {}
    for i = 1, math.min(most, #up) do
        out[i] = up[i].k .. "=" .. up[i].n
    end
    return string.format("%d|%d|%d|%.1f|%.1f|%s", r.ended, r.played, r.spots, r.from, r.to, table.concat(out, ";"))
end

local function read(text: string): Record?
    local ended, time, spots, from, to, rest = string.match(text, "^(%d+)|(%d+)|(%d+)|([%d.]+)|([%d.]+)|(.*)$")
    if ended == nil then
        return nil
    end
    local gains: Gains = {}
    for k, n in string.gmatch(rest, "([^;=]+)=(%d+)") do
        gains[k] = tonumber(n) :: number
    end
    return { ended = tonumber(ended) or 0, played = tonumber(time) or 0, spots = tonumber(spots) or 0, from = tonumber(from) or 0,
        to = tonumber(to) or 0, gains = gains }
end

-- This session so far, with what came before the mod was started again.
local function now_so_far(): Record
    local b = before
    local gains: Gains = if b ~= nil then table.clone(b.gains) else {}
    for k, n in pairs(last) do
        local was = (base :: Gains)[k]
        if was ~= nil and n > was then
            gains[k] = (gains[k] or 0) + n - was
        end
    end
    return { ended = host.now() or 0, played = played + (if b ~= nil then b.played else 0),
        spots = math.max(0, last_spots - base_spots) + (if b ~= nil then b.spots else 0),
        from = if b ~= nil then b.from else base_pct, to = last_pct, gains = gains }
end

local function worth_it(r: Record): boolean
    return r.played >= 60 and (r.spots > 0 or r.to >= r.from + 0.05 or next(r.gains) ~= nil)
end

function session.save()
    if base == nil then
        return
    end
    local r = now_so_far()
    if not worth_it(r) then
        return
    end
    local out = { write(r, 100) }
    for i = 1, math.min(PAST - 1, #past) do
        table.insert(out, write(past[i], 5))
    end
    host.keep("sessions", table.concat(out, "\n"))
end

local function begin(dt: number, pct: number, spots: number, counts: Gains)
    local b = before
    if b ~= nil and (pct < b.to - 0.05 or pct > b.to + JUMP) then -- started again soon, but with another save
        table.insert(past, 1, b)
        before = nil
    end
    brought = false
    base, last = table.clone(counts), counts
    base_pct, last_pct, base_spots, last_spots = pct, pct, spots, spots
    played, saved_at = dt, 0
end

-- Another save was loaded: what was done so far is a session of its own.
local function other_save(pct: number, spots: number, counts: Gains): boolean
    if pct < last_pct - 0.05 or pct > last_pct + JUMP or (spots > last_spots + MANY and not brought) then
        return true
    end
    for k, n in pairs(counts) do
        if string.sub(k, 1, 2) == "p:" and n < (last[k] or 0) then -- the game's own counts only go up
            return true
        end
    end
    return false
end

-- Now and then, once the game has given all its counts. dt: seconds since the last time.
function session.look(dt: number, pct: number, spots: number, counts: Gains)
    if base == nil then
        wait -= dt
        if wait > 0 then
            return
        end
        begin(dt, pct, spots, counts)
        host.log("session: from " .. string.format("%.1f%%", pct))
        return
    end
    if other_save(pct, spots, counts) then
        session.save()
        local r = now_so_far()
        if worth_it(r) then
            table.insert(past, 1, r)
        end
        before, base, wait = nil, nil, 90
        host.log("session: another save")
        return
    end
    played += dt
    for k, n in pairs(counts) do
        local b = base :: Gains
        if b[k] == nil then -- the game has only now given this one
            b[k] = n
        elseif brought then -- not found in this session
            b[k] += n - (last[k] or n)
        end
        last[k] = n
    end
    if brought then
        base_spots += spots - last_spots
        brought = false
    end
    last_pct, last_spots = pct, spots
    if played - saved_at >= SAVE_EVERY then
        saved_at = played
        session.save()
    end
end

-- The page ---------------------------------------------------------------------------------

local function time_text(s: number): string
    local min = math.floor(s / 60)
    return if min < 60 then string.format("%d min", min) else string.format("%d h %d min", min // 60, min % 60)
end

local function pct_text(r: Record): string
    return if r.to >= r.from + 0.05 then string.format("%.1f%% %s %.1f%%", r.from, LOOK.arrow, r.to) else string.format("%.1f%%", r.to)
end

local function ago(r: Record, now: number?): string
    if now == nil or r.ended == 0 or now < r.ended then
        return host.L("Before")
    end
    local h = (now - r.ended) // 3600
    if h < 1 then
        return host.F("%d min ago", math.max(1, (now - r.ended) // 60))
    elseif h < 24 then
        return host.F("%d h ago", h)
    elseif h < 48 then
        return host.L("1 day ago")
    end
    return host.F("%d days ago", h // 24)
end

local function sorted(gains: Gains): { { key: string, by: number } }
    local a = {}
    for k, n in pairs(gains) do
        if host.tracked[k] ~= nil then
            table.insert(a, { key = k, by = n })
        end
    end
    table.sort(a, function(p, q)
        return if p.by == q.by then p.key < q.key else p.by > q.by
    end)
    return a
end

local kept: { [string]: any } = {} -- its lines: the same ones each time, because a list can be open under one
-- Fills the page: this session, what went up in it, then the ones before.
function session.fill(lines: { any })
    table.clear(lines)
    local function add(name: string, value: string, hint: string, more: any?)
        local l: any = kept[name] or {}
        if table.find(lines, l) ~= nil then
            l = {} -- two old sessions of the same day
        end
        kept[name] = l
        l.name, l.value, l.hint, l.fixed = name, value, hint, true
        for k, v in pairs(more or {}) do
            l[k] = v
        end
        table.insert(lines, l)
    end
    if base == nil then
        add("This Session", "-", "The game has not given its counts yet. This takes about a minute.", { icon = "clock" })
    else
        local r = now_so_far()
        add("This Session", time_text(r.played), "How long you have played in this session.", { icon = "clock" })
        add("Progress", pct_text(r), "The game's own percentage, then and now.", { icon = "nextup" })
        local rate = if r.played >= 600 and r.spots > 0 then " (" .. host.F("%d an hour", math.max(1, math.floor(r.spots * 3600 / r.played + 0.5))) .. ")" else ""
        add("Spots Found", r.spots .. rate, "Everything on your lists that was ticked, by the game or by you.", { icon = "check" })
        for _, g in ipairs(sorted(r.gains)) do
            local l = host.tracked[g.key]
            add(l.name, "+" .. g.by, l.hint, { cat = l.cat })
        end
    end
    local now = host.now()
    for _, r in ipairs(past) do
        local parts = {}
        for i, g in ipairs(sorted(r.gains)) do
            if i <= 4 then
                table.insert(parts, "+" .. g.by .. " " .. host.L(host.tracked[g.key].name))
            end
        end
        table.insert(parts, 1, pct_text(r))
        add(ago(r, now), host.F("%d found", r.spots) .. ", " .. time_text(r.played), table.concat(parts, ", ") .. ".", { icon = "clock", dim = true, plain = true })
    end
end

-- Ticks came from the other copy of the mod: they were not found now.
function session.imported()
    brought = true
end

-- As if nothing was looked at yet (for the tests).
function session.again()
    table.clear(past)
    before, base, wait = nil, nil, 0
    last = {}
end

function session.use(menu: any)
    host = menu
    local text = vise.storage.get("sessions")
    if type(text) == "string" then
        for line in string.gmatch(text, "[^\n]+") do
            local r = read(line)
            if r ~= nil and #past < PAST then
                table.insert(past, r)
            end
        end
    end
    local now, newest = host.now(), past[1]
    if now ~= nil and newest ~= nil and newest.ended > 0 and now >= newest.ended and now - newest.ended < GOES_ON then
        before = table.remove(past, 1)
        host.log("session: goes on")
    end
end

return session
