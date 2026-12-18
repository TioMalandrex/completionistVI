--!strict
-- CompletionistVI: brings over the ticks from your other copy of the mod (PS5 or another PC).
-- Put that copy's completionist.json in scripts/.data/ and name it completionist_import.json.
-- At the next start the ticks are added to this copy's, once, and that file is emptied.
-- With no such file this script does nothing.

local text = vise.storage.get("ticked")
if type(text) == "string" and text ~= "" then
    local taken = false
    vise.events.on("completionist_import_done", function(n: any)
        taken = true
        vise.log("completionist: import: " .. tostring(n) .. " new ticks")
    end)
    vise.on_tick(function()
        while not taken do
            vise.events.emit("completionist_import", text) -- the menu may not be loaded yet: ask again
            vise.wait(2000)
        end
        vise.storage.clear()
    end)
end
