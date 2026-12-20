--!strict
-- The order of an open list and of the lines of a page.

local search = require("completionist_search")

local sort = {}

-- A name as it is compared: "É" next to "e", and 2 before 10.
local function plain(s: string): string
    s = search.plain(s)
    if string.find(s, "%d") ~= nil then
        s = string.gsub(s, "%d+", function(d)
            return string.rep("0", 6 - #d) .. d
        end)
    end
    return s
end

-- What a spot belongs to: its set or deck, or its list where the spots come from several.
local function group(s: any, cat: any): string?
    if cat.mixed then
        return s.cat.name
    end
    local note = s.note or ""
    return string.match(note, "^Set: ([^.]+)") or string.match(note, "^Deck: ([^.]+)")
end
sort.group = group

-- The orders that make sense for a list.
function sort.choices(cat: any): { string }
    local out = {}
    for _, s in ipairs(cat.spots) do
        if not s.nowhere then
            out[1] = "near"
            break
        end
    end
    table.insert(out, "name")
    if cat.spots[1] ~= nil and group(cat.spots[1], cat) ~= nil then
        table.insert(out, "group")
    end
    return out
end

-- What an order is called.
function sort.name(how: string, cat: any, L: (string) -> string): string
    if how == "near" then
        return L("Closest")
    elseif how == "name" then
        return L("Name")
    elseif cat.mixed then
        return L("List")
    end
    local head = string.match(cat.spots[1].note or "", "^%a+: ") or ""
    return (string.gsub(L(head), ":%s*$", "")) -- "Set: " and "Deck: " have their translations already
end

-- list: the closest first, as it stays when names or groups are the same.
function sort.list(list: { any }, cat: any, how: string, L: (string) -> string)
    if how == "near" then
        return
    end
    local key: { [any]: string } = {}
    local of: { [string]: string } = {}
    for _, s in ipairs(list) do
        if how == "name" then
            key[s] = plain(s.name)
        else
            local g = group(s, cat) or ""
            of[g] = of[g] or plain(L(g))
            key[s] = of[g]
        end
    end
    table.sort(list, function(a: any, b: any)
        local p, q = key[a], key[b]
        if p ~= q then
            return p < q
        elseif a.dist ~= b.dist then
            return a.dist < b.dist
        end
        return a.id < b.id
    end)
end

-- The lines of a page. What leads somewhere else (search, the closest ones) and the trophy that counts the others stay on top.
function sort.page(page: any, how: string, L: (string) -> string)
    local key: { [any]: string } = {}
    for i, l in ipairs(page.lines) do
        l.nth = l.nth or i -- where it is in the standard order
        l.first = l.action ~= nil or l.cat == "near" or l.count == "others"
        if how == "name" then
            key[l] = plain(L(l.name))
        end
    end
    table.sort(page.lines, function(a: any, b: any)
        if a.first ~= b.first then
            return a.first
        elseif not a.first then
            if how == "name" and key[a] ~= key[b] then
                return key[a] < key[b]
            elseif how == "done" then
                if (a.done == true) ~= (b.done == true) then
                    return b.done == true -- nothing left to do: last
                elseif (a.part or 0) ~= (b.part or 0) then
                    return (a.part or 0) > (b.part or 0)
                end
            end
        end
        return a.nth < b.nth
    end)
end

return sort
