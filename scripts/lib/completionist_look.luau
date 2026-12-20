--!strict
-- How the CompletionistVI menu looks: its colours (themes) and its picture of icons. One icon is one piece, like one
-- letter: the game draws a limited number of pieces in a frame, so the menu has no room for shapes made of many.

local UI = require("ui_kit")
local ART: any = require("completionist_art")
local Draw: any = UI.draw

local look = {}

-- panel, head: the backgrounds. accent: the row picked, bars, button names; ink: what is written on it. good: done.
-- gold: counts for 100%. text, soft: writing. track: the empty part of a bar. line: thin lines.
export type Theme = { [string]: { number } }
local THEMES: { [string]: Theme } = {
    vice = { panel = { 20, 15, 34, 0.96 }, head = { 62, 26, 88, 0.97 }, accent = { 255, 92, 158, 1 }, ink = { 30, 14, 40, 1 }, good = { 64, 220, 200, 1 },
        gold = { 255, 206, 84, 1 }, text = { 246, 240, 250, 1 }, soft = { 178, 166, 194, 1 }, track = { 255, 255, 255, 0.13 }, line = { 255, 255, 255, 0.1 } },
    tide = { panel = { 9, 24, 38, 0.96 }, head = { 10, 58, 82, 0.97 }, accent = { 62, 205, 226, 1 }, ink = { 5, 28, 42, 1 }, good = { 142, 232, 140, 1 },
        gold = { 255, 214, 102, 1 }, text = { 236, 247, 250, 1 }, soft = { 150, 180, 194, 1 }, track = { 255, 255, 255, 0.13 }, line = { 255, 255, 255, 0.1 } },
    dusk = { panel = { 36, 18, 28, 0.96 }, head = { 112, 38, 46, 0.97 }, accent = { 255, 146, 74, 1 }, ink = { 48, 18, 18, 1 }, good = { 246, 214, 108, 1 },
        gold = { 255, 206, 84, 1 }, text = { 255, 243, 234, 1 }, soft = { 208, 172, 164, 1 }, track = { 255, 255, 255, 0.14 }, line = { 255, 255, 255, 0.1 } },
    paper = { panel = { 250, 244, 232, 0.97 }, head = { 255, 222, 170, 0.98 }, accent = { 222, 58, 108, 1 }, ink = { 255, 250, 244, 1 }, good = { 0, 134, 124, 1 },
        gold = { 196, 126, 0, 1 }, text = { 44, 32, 52, 1 }, soft = { 112, 98, 116, 1 }, track = { 44, 32, 52, 0.14 }, line = { 44, 32, 52, 0.13 } },
    night = { panel = { 8, 8, 10, 0.96 }, head = { 26, 26, 30, 0.98 }, accent = { 244, 244, 246, 1 }, ink = { 14, 14, 18, 1 }, good = { 130, 220, 150, 1 },
        gold = { 255, 206, 84, 1 }, text = { 244, 244, 246, 1 }, soft = { 162, 162, 170, 1 }, track = { 255, 255, 255, 0.16 }, line = { 255, 255, 255, 0.12 } },
    ember = { panel = { 10, 10, 12, 0.97 }, head = { 36, 19, 12, 0.98 }, accent = { 255, 106, 26, 1 }, ink = { 12, 12, 14, 1 }, good = { 95, 211, 138, 1 },
        gold = { 255, 197, 61, 1 }, text = { 242, 240, 236, 1 }, soft = { 157, 155, 162, 1 }, track = { 255, 255, 255, 0.1 }, line = { 255, 255, 255, 0.08 } },
}
look.choices = { { "vice", "Vice" }, { "tide", "Tide" }, { "dusk", "Dusk" }, { "paper", "Paper" }, { "night", "Night" }, { "ember", "Ember" } }

-- From one value to another. The letters of the PS5 version have no good arrow.
look.arrow = if (vise :: any).platform == "ps5" then ">" else "\u{2192}"

local C: Theme = {}
look.colours = C -- the same table always, so everything that has it follows
function look.use(id: string)
    for k, v in pairs(THEMES[id] or THEMES.vice) do
        C[k] = v
    end
    C.fold = { C.track[1], C.track[2], C.track[3], 0.045 } -- behind the rows of an open list
end
look.use("vice")

local cells: { [string]: number } = {}
for i, name in ipairs(ART.names) do
    cells[name] = i - 1
end

local function picture(): any
    return Draw.picture("lib/completionist_art.png", "completionist_art")
end

-- A piece of our picture; part: how much of its width. False when there is no picture.
local function piece(name: string, x: number, y: number, w: number, h: number, c: { number }, from: number, to: number): boolean
    local p, cell = picture(), cells[name]
    if p == nil or cell == nil then
        return false
    end
    local rows = (vise :: any).gameui.art_rows or { 0, ART.h }
    local u, v = cell % ART.cols * ART.cell + 1, cell // ART.cols * ART.cell + 1 + rows[1]
    local size = ART.cell - 2
    Draw.image(p, x, y, w, h, c, { (u + size * from) / ART.w, v / rows[2], (u + size * to) / ART.w, (v + size) / rows[2] })
    return true
end

function look.icon(name: string, x: number, y: number, size: number, c: { number }): boolean
    return piece(name, x, y, size, size, c, 0, 1)
end

-- A row with round ends: three pieces.
function look.pill(x: number, y: number, w: number, h: number, c: { number })
    local e = math.floor(h * 0.35)
    if piece("left", x, y, e, h, c, 0, 0.35) then
        Draw.rect(x + e, y, w - e * 2, h, c)
        piece("right", x + w - e, y, e, h, c, 0.65, 1)
    else
        Draw.rect(x, y, w, h, c)
    end
end

-- The panel, with round corners, and its head in another colour.
function look.panel(x: number, y: number, w: number, h: number, head: number)
    local r = 18
    local function corner(qx: number, qy: number, c: { number })
        local cx, cy = if qx == 0 then x else x + w - r, if qy == 0 then y else y + h - r
        if not look.icon("c" .. qx .. qy, cx, cy, r, c) then
            Draw.rect(cx, cy, r, r, c)
        end
    end
    corner(0, 0, C.head)
    corner(1, 0, C.head)
    Draw.rect(x + r, y, w - r * 2, r, C.head)
    Draw.rect(x, y + r, w, head - r, C.head)
    Draw.rect(x, y + head, w, h - head - r, C.panel)
    corner(0, 1, C.panel)
    corner(1, 1, C.panel)
    Draw.rect(x + r, y + h - r, w - r * 2, r, C.panel)
end

return look
