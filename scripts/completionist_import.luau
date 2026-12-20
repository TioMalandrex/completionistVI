--!strict
-- CompletionistVI: brings over the ticks from your other copy of the mod (PS5 or another PC).
-- Put that copy's completionist.json in scripts/.data/ and name it completionist_import.json.
-- At the next start the ticks are added to this copy's, once, and that file is emptied.
-- With no such file this script does nothing.

-- VISE only sends up to 4 KB at once, and only saves up to 16 KB in one text: "ticked", "ticked2" and so on are sent in pieces.
local pieces: { string } = {}
local n, text = 1, vise.storage.get("ticked")
while type(text) == "string" do
    local piece, size = {}, 0
    for id in string.gmatch(text, "[^\n]+") do
        if size + #id + 1 > 4000 then
            table.insert(pieces, table.concat(piece, "\n"))
            piece, size = {}, 0
        end
        table.insert(piece, id)
        size += #id + 1
    end
    if size > 0 then
        table.insert(pieces, table.concat(piece, "\n"))
    end
    n += 1
    text = vise.storage.get("ticked" .. n)
end

if #pieces > 0 then
    local taken, new = false, 0
    vise.events.on("completionist_import_done", function(by: any)
        if not taken then
            taken = true
            new += tonumber(by) or 0
        end
    end)
    vise.on_tick(function()
        if #pieces == 0 then
            return -- all sent
        end
        while #pieces > 0 do
            taken = false
            while not taken do
                vise.events.emit("completionist_import", pieces[1]) -- the menu may not be loaded yet: ask again
                for _ = 1, 20 do
                    if not taken then
                        vise.wait(100)
                    end
                end
            end
            table.remove(pieces, 1)
        end
        vise.log("completionist: import: " .. new .. " new ticks")
        vise.storage.clear()
    end)
end
