--!strict
-- The progress box of CompletionistVI: the game's percentage and the count of the list you are busy with, small, on the
-- screen while you play. Also the real time, for the sessions.

local UI = require("ui_kit")
local LOOK: any = require("completionist_look")
local Draw: any = UI.draw
local C = LOOK.colours

local box = {}

-- When nothing should be on the screen. Each of these is asked only as long as the game has it.
local HIDE: { { string } } = {
    { "a cutscene", "ANIMSCENE::_IS_CUTSCENE_PLAYING" },
    { "a fade", "CAMERA::IS_SCREEN_FADED_OUT" },
    { "a fade", "CAMERA::IS_SCREEN_FADING_OUT" },
    { "loading", "DLC::GET_IS_LOADING_SCREEN_ACTIVE" },
    { "the change of character", "STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS" },
}
local hidden: string? = "nothing known yet"
local cat: any = nil
local shown = 0 -- seconds, to fade in

-- Twice a second. list: the one the player is busy with.
function box.look(list: any)
    cat = list
    local now: string? = nil
    for i = #HIDE, 1, -1 do
        local ok, on = pcall(vise.native.call, HIDE[i][2], "->b")
        if not ok then
            vise.log("completionist: the progress box cannot ask for " .. HIDE[i][1])
            table.remove(HIDE, i)
        elseif on == true then
            now = HIDE[i][1]
        end
    end
    if now ~= hidden then
        vise.log("completionist: progress box: " .. (if now ~= nil then "hidden, " .. now else "can be seen"))
        hidden = now
        shown = 0
    end
end

local H = 38

-- where: "top", "top_left", "top_right" or "bottom_right".
function box.draw(where: string, pct: number, L: (string) -> string)
    if hidden ~= nil then
        return
    end
    shown = math.min(1, shown + 0.1)
    local left = string.format("%.1f%%", pct)
    local w1 = Draw.measure(left, 21, "bold")
    local name, count, w2, w3 = "", "", 0, 0
    if cat ~= nil then
        name, count = L(cat.name), string.format("%d/%d", cat.found, cat.total)
        w2, w3 = Draw.measure(name, 20, "plain"), Draw.measure(count, 20, "bold")
    end
    local w = 14 + 20 + 7 + w1 + 16 + (if cat ~= nil then 12 + 22 + 8 + w2 + 9 + w3 else 0)
    local x, y = (Draw.width() - w) / 2, 22
    if where == "top_left" then
        x, y = 48, 44
    elseif where == "top_right" then
        x, y = Draw.width() - 48 - w, 102 -- between the money and the messages of the PS5 version
    elseif where == "bottom_right" then
        x, y = Draw.width() - 48 - w, Draw.height() - 48 - H
    end
    Draw.set_alpha(shown)
    LOOK.pill(x, y, w, H, { C.panel[1], C.panel[2], C.panel[3], 0.82 })
    x += 14
    LOOK.icon("nextup", x, y + 9, 20, C.gold)
    x += 27
    Draw.text(left, x, y + 7, { size = 21, color = C.text, face = "bold" })
    if cat ~= nil then
        x += w1 + 12
        Draw.rect(x, y + 9, 1, H - 18, C.soft)
        x += 12
        LOOK.icon(cat.id, x, y + 8, 22, C.accent)
        x += 30
        Draw.text(name, x, y + 8, { size = 20, color = C.text })
        Draw.text(count, x + w2 + 9, y + 8, { size = 20, color = C.good, face = "bold" })
    end
    Draw.set_alpha(1)
end

-- Seconds since 1970, or nil when there is no clock: VISE has vise.time, the PS5 version has os.
function box.now(): number?
    local clock = (vise :: any).time
    local ok, t = pcall(function()
        if clock ~= nil then
            return clock.now()
        end
        return (os :: any).time()
    end)
    return if ok and type(t) == "number" and t > 1.7e9 and t < 4e9 then math.floor(t) else nil
end

return box
