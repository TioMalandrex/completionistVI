local T = require("vise_test")

local SET, SIG = "HUD::_SET_NEW_WAYPOINT_AT_COORD", "f32,f32,f32,i32"

local function tap(k)
    T.press(k)
    T.wait(250)
end

-- what the game would answer once the destination is set
local function follow()
    local c = T.calls(SET, SIG)
    local last = c[#c]
    T.fake("MAP::IS_WAYPOINT_ACTIVE", "b", true)
    T.fake("MAP::_GET_WAYPOINT_COORDS", "v3", last[1], last[2], last[3])
end

T.test("loads every spot", function()
    T.fake("PLAYER::PLAYER_PED_ID", "h", 1)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", 0, 0, 0)
    T.logged("4223 spots in 52 categories")
    T.wait(100)
    T.logged("controls: the D-pad in vehicles and the on-foot switch-off are in")
end)

T.test("nearest spot of a line becomes the destination", function()
    T.wait(300)
    tap("F3")
    tap("E") -- past What Next
    tap("DOWN")
    tap("DOWN") -- gang operations
    tap("F")
    T.equal(#T.calls(SET, SIG), 1)
    follow()
end)

T.test("clear removes our destination", function()
    tap("SPACE")
    T.equal(#T.calls("MAP::SET_WAYPOINT_OFF"), 1)
end)

T.test("a spot marked found is no longer the destination", function()
    tap("RETURN")
    tap("DOWN")
    tap("RETURN")
    T.equal(#T.calls(SET, SIG), 2)
    follow()
    tap("SPACE")
    T.equal(#T.calls("MAP::SET_WAYPOINT_OFF"), 2)
end)

T.test("a destination set by the player is left alone", function()
    tap("RETURN")
    T.fake("MAP::_GET_WAYPOINT_COORDS", "v3", 5000, 5000, 0)
    T.wait(3500)
    T.equal(#T.calls("MAP::SET_WAYPOINT_OFF"), 2)
    tap("BACK")
    tap("BACK")
end)

T.test("the pad shortcut opens the menu", function()
    T.pad_hold("R3")
    T.wait(100)
    T.pad_press("DPAD_DOWN")
    T.wait(250)
    T.pad_release("R3")
    T.pad_press("Y")
    T.wait(250)
    T.equal(#T.calls(SET, SIG), 4)
end)

T.test("arriving clears the destination", function()
    follow()
    local c = T.calls(SET, SIG)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", c[4][1], c[4][2], c[4][3])
    T.wait(1200)
    T.equal(#T.calls("MAP::SET_WAYPOINT_OFF"), 3)
end)

T.test("the game's counts and found items are used", function()
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", -6451, 2828, 6) -- beside a flamingo
    T.fake("COLLECTABLE::_COLLECTABLE_CATEGORY_GET_COUNT", "i32", 125)
    T.fake("COLLECTABLE::_COLLECTABLE_CATEGORY_GET_NUM_FOUND", "i32", 5)
    T.wait(14000)
    T.equal(T.log_count("ticked"), 0)
    T.fake("COLLECTABLE::_COLLECTABLE_CATEGORY_GET_NUM_FOUND", "i32", 6)
    T.fake("COLLECTABLE::_COLLECTABLE_GET_NUM_FOUND", "i32", 1)
    T.wait(14000)
    T.logged("f--6451-2828 ticked")
end)

T.test("a counted spot leads on to the next one", function()
    tap("E") -- Exploration, the menu is still open
    for _ = 1, 7 do
        tap("DOWN")
    end
    local before = #T.calls(SET, SIG)
    tap("F") -- nearest flamingo
    local c = T.calls(SET, SIG)
    T.equal(#c, before + 1)
    follow()
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", c[#c][1], c[#c][2], c[#c][3])
    T.wait(1200) -- there: the destination goes away
    T.fake("MAP::IS_WAYPOINT_ACTIVE", "b", false)
    T.fake("COLLECTABLE::_COLLECTABLE_CATEGORY_GET_NUM_FOUND", "i32", 7)
    T.wait(20000)
    local now = T.calls(SET, SIG)
    T.equal(#now, before + 2)
    T.equal(now[#now][1] ~= c[#c][1], true)
end)

T.test("labs the game knows as done are ticked", function()
    T.fake("STREAMING::IS_IPL_ACTIVE_HASH", "b", true)
    T.wait(20000)
    T.equal(#T.calls("STREAMING::IS_IPL_ACTIVE_HASH") >= 20, true)
end)

T.test("an animal's areas go on the map and off again", function()
    local ADD = "MAP::BLIP_ADD_FOR_RADIUS"
    T.fake(ADD, "i32", 77)
    T.fake("MAP::GET_BLIP_COORDS", "v3", 5, 5, 0)
    T.wait(3000) -- the pins of the minimap are made first
    local before = #T.calls(ADD)
    tap("E")
    tap("E") -- Discovery
    tap("DOWN")
    tap("DOWN") -- animals
    tap("RETURN")
    tap("RETURN")
    local n = #T.calls(ADD)
    T.equal(n > before and n <= before + 24, true)
    T.wait(6000)
    T.equal(#T.calls(ADD), n) -- still there: not drawn twice
    tap("RETURN")
    T.equal(#T.calls("MAP::REMOVE_BLIP") >= n - before, true)
end)

T.test("animals the game knows as studied are ticked", function()
    local ADD = "MAP::BLIP_ADD_FOR_RADIUS"
    T.fake(ADD, "i32", 77)
    T.fake("PLAYER::_GET_HAS_PLAYER_DISCOVERED_CHARACTER_NAME_SP", "b", true)
    T.wait(20000)
    local before = #T.calls(ADD)
    tap("BACKSPACE") -- the list was open from the test before: close it
    tap("RETURN") -- and open it again
    tap("RETURN") -- areas of the first one to find
    T.equal(#T.calls(ADD), before) -- none left to find
end)

T.test("a tour leads from one spot to the next", function()
    T.fake("MAP::BLIP_ADD_FOR_RADIUS", "i32", 0)
    T.fake("MAP::IS_WAYPOINT_ACTIVE", "b", false)
    tap("BACKSPACE") -- back to Discovery
    tap("Q")
    tap("Q") -- Exploration
    for _ = 1, 7 do
        tap("DOWN")
    end
    T.wait(3500)
    tap("SPACE") -- flamingos
    T.logged("tour of flamingo: 10 stops")
    local c = T.calls(SET, SIG)
    local first = c[#c]
    follow()
    T.wait(1200)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", first[1], first[2], first[3])
    T.wait(1200) -- reached
    T.logged("destination cleared")
    T.fake("MAP::IS_WAYPOINT_ACTIVE", "b", false)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", first[1] + 100, first[2], first[3])
    T.wait(1500) -- and left behind
    c = T.calls(SET, SIG)
    T.equal(c[#c][1] ~= first[1] or c[#c][2] ~= first[2], true)
    tap("SPACE") -- ends it
end)

T.test("a spot close by is announced once", function()
    T.equal(T.log_count("nearby: "), 0) -- not while the menu is open
    tap("F3")
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", -6451, 2828, 6) -- this flamingo is ticked: not that one
    T.wait(60000)
    local n = T.log_count("nearby: ")
    T.equal(T.log_count("nearby: f--6451-2828"), 0)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", -4012, -3581, 2) -- an effigy
    T.wait(40000)
    T.logged("nearby: e-01")
    T.equal(T.log_count("nearby: e-01"), 1)
    T.equal(T.log_count("nearby: ") > n, true)
end)

T.test("the shortcut can be changed", function()
    tap("F3") -- on Exploration
    for _ = 1, 3 do
        tap("Q") -- Story, What Next, Settings
    end
    tap("RETURN") -- F3 -> F4
    tap("F4") -- closes
    tap("F4") -- opens
    tap("LEFT") -- F4 -> F3: only if it is open
    tap("F3")
    tap("F3")
    tap("LEFT") -- round to the last ones
    T.logged("settings: key END")
    tap("LEFT")
    T.logged("settings: key HOME")
    tap("HOME") -- closes
    tap("HOME") -- opens
    tap("RIGHT")
    tap("RIGHT")
    tap("RIGHT")
    T.logged("settings: key F4")
end)

T.test("low hints lead to an area, right shows the exact spot", function()
    local ADD = "MAP::BLIP_ADD_FOR_RADIUS"
    T.fake(ADD, "i32", 77)
    T.fake("MAP::IS_WAYPOINT_ACTIVE", "b", false)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", -2000, 2000, 0)
    tap("Q") -- Map
    tap("DOWN")
    tap("DOWN")
    tap("RIGHT")
    T.logged("settings: hint 150")
    tap("E")
    tap("E")
    tap("E")
    tap("E") -- Exploration
    for _ = 1, 7 do
        tap("DOWN")
    end
    tap("RETURN") -- flamingos
    tap("RETURN") -- route to the first one
    local c, a = T.calls(SET, SIG), T.calls(ADD)
    local low, circle = c[#c], a[#a]
    T.equal(circle[4], 0x43160000) -- 150 as the tool writes it
    follow()
    tap("RIGHT")
    c = T.calls(SET, SIG)
    local high = c[#c]
    local off = math.sqrt((high[1] - low[1]) ^ 2 + (high[2] - low[2]) ^ 2)
    T.equal(off >= 29 and off <= 121, true) -- in the circle, not in the middle
    follow()
    tap("RIGHT") -- hidden again: the same circle as before
    c = T.calls(SET, SIG)
    T.equal(math.abs(c[#c][1] - low[1]) < 0.1 and math.abs(c[#c][2] - low[2]) < 0.1, true)
    follow()
    -- at the edge of the circle: arrived, and the circle stays
    local gone = T.log_count("look: off the map")
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", low[1] + 140, low[2], 0)
    T.wait(1500)
    T.fake("MAP::IS_WAYPOINT_ACTIVE", "b", false)
    T.equal(T.log_count("look: off the map"), gone)
    tap("SPACE") -- found: the circle goes
    T.equal(T.log_count("look: off the map"), gone + 1)
end)

T.test("each hint level has its own circle", function()
    tap("BACKSPACE")
    for _ = 1, 4 do
        tap("Q")
    end
    tap("DOWN")
    tap("DOWN")
    for _, v in ipairs({ { 100, 0x42C80000 }, { 50, 0x42480000 } }) do
        tap("RIGHT")
        T.logged("settings: hint " .. v[1])
        for _ = 1, 4 do
            tap("E")
        end
        for _ = 1, 7 do
            tap("DOWN")
        end
        tap("F") -- nearest flamingo
        local a = T.calls("MAP::BLIP_ADD_FOR_RADIUS")
        T.equal(a[#a][4], v[2])
        follow()
        tap("SPACE") -- clear
        T.fake("MAP::IS_WAYPOINT_ACTIVE", "b", false)
        for _ = 1, 4 do
            tap("Q")
        end
        tap("DOWN")
        tap("DOWN")
    end
    for _, v in ipairs({ 25, 10, 5 }) do
        tap("RIGHT")
        T.logged("settings: hint " .. v)
    end
    local before = T.log_count("look: 1 of 1")
    tap("RIGHT") -- exact spot: no circle
    T.logged("settings: hint 0")
    for _ = 1, 4 do
        tap("E")
    end
    for _ = 1, 7 do
        tap("DOWN")
    end
    tap("F")
    T.equal(T.log_count("look: 1 of 1"), before)
end)

T.test("ticks from the other copy are added once", function()
    vise.events.emit("completionist_import", "a-1359-1245\nnot-a-spot")
    T.wait(1200)
    T.logged("2 ticks brought over")
    vise.events.emit("completionist_import", "a-1359-1245")
    T.wait(1200)
    T.equal(T.log_count("ticks brought over"), 1)
end)

T.test("the report goes to the log", function()
    for _ = 1, 3 do
        tap("Q") -- Story, What Next, Settings
    end
    for _ = 1, 6 do
        tap("DOWN")
    end
    tap("RIGHT") -- Language: English -> Spanish
    T.logged("settings: lang es")
    tap("DOWN")
    tap("RETURN") -- Report a Problem
    T.logged("report: CompletionistVI 1.4.0 on PC")
    tap("UP")
    tap("RIGHT") -- Romanian
    tap("RIGHT") -- German
    T.logged("settings: lang de")
    tap("RIGHT") -- Brazilian Portuguese
    T.logged("settings: lang pt")
    tap("RIGHT") -- back to English
    T.logged("settings: lang en")
end)

T.test("the menu tells what went up since it was last opened", function()
    tap("F4") -- closes (the shortcut is F4 since an earlier test)
    T.wait(1000)
    tap("F4") -- opens on Settings: the counts are kept
    T.wait(1000)
    tap("Q")
    tap("Q")
    tap("Q") -- Map, More, Extras
    tap("DOWN")
    tap("DOWN")
    tap("RETURN") -- Books & Comics
    tap("SPACE") -- found
    tap("SPACE") -- the next one too
    tap("F4")
    T.wait(1000)
    tap("F4")
    T.wait(1000)
    T.logged("since last time: +2 Books & Comics")
    tap("F4")
end)

T.test("a vehicle can be ticked by hand", function()
    tap("F4")
    T.wait(500)
    tap("BACKSPACE") -- Extras, the list from the test before
    tap("Q") -- Stunts
    tap("Q") -- Discovery
    tap("RETURN") -- Vehicles: all found since the test with the studied animals
    tap("E")
    tap("E") -- All
    local off, on = T.log_count("by hand, not found: m-"), T.log_count("by hand, found: m-")
    tap("RETURN") -- no place to go to, so accept ticks
    T.equal(T.log_count("by hand, not found: m-"), off + 1)
    tap("RETURN")
    T.equal(T.log_count("by hand, found: m-"), on + 1)
    tap("Q")
    tap("Q") -- To find
    tap("F4")
end)

T.test("a whole list goes on the map, and only what changes is drawn again", function()
    local ADD, GONE = "MAP::BLIP_ADD_FOR_RADIUS", "MAP::REMOVE_BLIP"
    T.fake(ADD, "i32", 77)
    T.fake("MAP::GET_BLIP_COORDS", "v3", 5, 5, 0)
    tap("F4") -- the list from the test before is still open
    T.wait(500)
    tap("BACKSPACE") -- Discovery
    tap("E") -- Stunts
    tap("DOWN")
    tap("RETURN") -- Stunt Jumps
    tap("SPACE") -- one is found
    tap("LEFT") -- To find: the closest 24
    T.logged("list-jump: 24 of 24 areas on the map")
    tap("E") -- Found
    tap("LEFT")
    T.wait(500)
    T.logged("list-jump: the whole list, 1 of 1 on the map, 1 found")
    tap("E") -- All
    tap("LEFT")
    T.wait(1000)
    T.logged("list-jump: the whole list, 130 of 130 on the map, 1 found")
    tap("SPACE") -- not found after all: only its pin is drawn again
    T.wait(14000)
    T.equal(T.log_count("drawn again, found: false"), 1)
    tap("SPACE") -- and found again
    T.wait(14000)
    T.equal(T.log_count("list-jump: the whole list, 130"), 1) -- not all of them again
    T.equal(T.log_count("drawn again, found: true"), 1)
    T.equal(T.log_count("drawn again"), 2)
    tap("LEFT") -- off the map
    T.wait(1000)
    T.logged("list-jump: off the map")
    T.equal(#T.calls(GONE), 64)
    local on, off = T.log_count("list-jump: the whole list, 130"), T.log_count("list-jump: off the map")
    T.hold("LEFT") -- held for long: still once
    T.wait(1500)
    T.release("LEFT")
    T.wait(1000)
    T.equal(T.log_count("list-jump: the whole list, 130"), on + 1)
    T.equal(T.log_count("list-jump: off the map"), off)
    tap("LEFT")
    T.equal(T.log_count("list-jump: off the map"), off + 1)
end)

T.test("a pin has the icon of its list, grey when found, and a name", function()
    local PINS = require("completionist_pins")
    local ICONS = require("completionist_icons")
    local count = 0
    for list, icon in pairs(ICONS) do
        count += if list == "frame" then 0 else 1
        T.equal(#icon, if list == "frame" then 64 * 64 else 48 * 48 / 3, list)
    end
    T.equal(count, 52)
    local styles, texts, released = {}, {}, 0
    PINS.api = {
        direct = function()
            return false
        end,
        sprite = function(name: string, o: any)
            T.equal(#o.rgba, o.width * o.height * 4)
            return if string.find(name, "_found", 1, true) then 2 else 1
        end,
        style = function(name: string, o: any)
            table.insert(styles, name)
            return 500 + o.sprite
        end,
        text = function(words: string)
            table.insert(texts, words)
            return 900 + #texts
        end,
        release = function()
            released += 1
        end,
    }
    local pink, grey = PINS.picture(ICONS.card, false), PINS.picture(ICONS.card, true)
    local at = (32 * 64 + 5) * 4 -- left of the icon, inside the edge
    T.equal(table.concat({ string.byte(pink, at + 1, at + 4) }, " "), "255 121 210 255")
    T.equal(table.concat({ string.byte(grey, at + 1, at + 4) }, " "), "160 160 168 255")
    T.equal(string.byte(pink, 4), 0) -- round corners
    T.fake("MAP::BLIP_ADD_FOR_RADIUS", "i32", 41)
    PINS.add("card", "Julian Cruz", false, 1, 2, 3, 30)
    T.fake("MAP::BLIP_ADD_FOR_RADIUS", "i32", 42)
    PINS.add("card", "Kandi (Found)", true, 1, 2, 3, 30)
    PINS.add("card", "Kandi (Found)", true, 1, 2, 3, 30)
    T.equal(table.concat(styles, " "), "completionist_card completionist_card_found") -- each made once
    T.equal(table.concat(texts, ", "), "Julian Cruz, Kandi (Found), Kandi (Found)")
    local calls = T.calls("MAP::BLIP_ADD_FOR_RADIUS", "u32")
    T.equal(calls[#calls - 2][1], 501)
    T.equal(calls[#calls][1], 502)
    local named = T.calls("MAP::_BLIP_SET_TEXT_BY_HASH", "i32,u32")
    T.equal(named[#named][1], 42)
    T.equal(named[#named][2], 903)
    T.equal(released, 1) -- the game gave the same id again
    PINS.remove(41)
    PINS.remove(42)
    T.equal(released, 3)
end)

T.test("one new icon a tick: more would take too much memory", function()
    local PINS = require("completionist_pins")
    local old, n = table.clone(PINS.api), 0
    PINS.api.direct = function() return false end
    PINS.api.sprite = function() n += 1 return n end
    PINS.api.style = function() return 100 + n end
    PINS.api.text = function() return 5 end
    T.fake("MAP::BLIP_ADD_FOR_RADIUS", "i32", 77)
    PINS.tick()
    local made = 0
    for _, list in ipairs({ "waink", "doubloon", "ocio", "watch", "style" }) do
        if PINS.ready(list, false) then
            PINS.add(list, "x", false, 1, 2, 3, 1)
            made += 1
        end
    end
    T.equal(made, 1)
    T.equal(n, 1)
    PINS.tick()
    T.equal(PINS.ready("waink", false), true) -- has its icon
    T.equal(PINS.ready("doubloon", false), true) -- the next one's turn
    for k, v in pairs(old) do
        PINS.api[k] = v
    end
end)

T.test("no icons of our own: the found pins are faded", function()
    local PINS = require("completionist_pins")
    local api = PINS.api
    PINS.api = {
        direct = function()
            return true
        end,
        sprite = function()
            error("not here")
        end,
    }
    PINS.again()
    T.fake("MAP::BLIP_ADD_MODIFIER", "b", true)
    T.fake("MAP::BLIP_ADD_FOR_RADIUS", "i32", 51)
    PINS.add("nothing", "Kandi", false, 1, 2, 3, 30)
    local before = #T.calls("MAP::BLIP_ADD_MODIFIER", "i32,u32")
    T.fake("MAP::BLIP_ADD_FOR_RADIUS", "i32", 52)
    PINS.add("nothing", "Kandi (Found)", true, 1, 2, 3, 30)
    local calls = T.calls("MAP::BLIP_ADD_MODIFIER", "i32,u32")
    T.equal(#calls, before + 1)
    T.equal(calls[#calls][1], 52)
    T.equal(calls[#calls][2], 0x3E96B5A9)
    PINS.api = api
end)

T.test("a full map: what does not fit is told once", function()
    local before = T.log_count("the whole list, 0 of 130")
    T.fake("MAP::BLIP_ADD_FOR_RADIUS", "i32", 0)
    tap("LEFT")
    T.wait(1000)
    T.equal(T.log_count("the whole list, 0 of 130") > before, true) -- tried again every 5 seconds
    tap("LEFT")
    tap("E") -- To find
    tap("BACKSPACE")
    tap("F4")
end)

T.test("the closest collectibles are on the minimap, and follow the player", function()
    T.fake("MAP::BLIP_ADD_FOR_RADIUS", "i32", 77)
    -- How many calls came after the last look; the tool keeps only the last 64.
    local seen = {}
    local function new(name)
        local a, old = T.calls(name), seen[name]
        seen[name] = a[#a]
        for n = 0, #a - 1 do
            local same = old ~= nil
            for k, v in (old or {}) do
                same = same and a[#a - n][k] == v
            end
            if same then
                return n
            end
        end
        return #a
    end
    local ADD = "MAP::BLIP_ADD_FOR_RADIUS"
    T.fake("MAP::GET_BLIP_COORDS", "v3", 5, 5, 0)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", -820, -555, 0)
    T.wait(3000)
    new(ADD)
    tap("F4") -- Stunts
    for _ = 1, 3 do
        tap("E") -- Extras, More, Map
    end
    for _ = 1, 3 do
        tap("DOWN")
    end
    for _ = 1, 4 do
        tap("LEFT") -- 100 m to off
    end
    T.logged("settings: reach 0")
    T.wait(2500)
    T.logged("minimap: off")
    new(ADD)
    for _ = 1, 4 do
        tap("RIGHT")
    end
    T.wait(2500)
    T.logged("minimap: within 100 m, 1 close")
    new(ADD)
    T.wait(5000)
    T.equal(new(ADD), 0) -- the same ones: not drawn twice
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", 9000, -9000, 0) -- far out at sea
    T.wait(2500)
    tap("RIGHT")
    T.logged("settings: reach 200")
    T.wait(2500)
    T.equal(new(ADD), 0)
    T.logged("minimap: within 200 m, 0 close")
    tap("DOWN")
    tap("RIGHT") -- no messages
    T.logged("settings: say false")
    tap("F4")
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", -4012, -3581, 0) -- an effigy
    local n = T.log_count("nearby: ")
    T.wait(40000)
    T.equal(T.log_count("nearby: "), n)
    T.equal(new(ADD) > 0, true) -- the pins are there all the same
    tap("F4")
    tap("RIGHT")
    T.logged("settings: say true")
end)

T.test("everything for 100% goes on the map, and one line clears it all", function()
    for _ = 1, 4 do
        tap("UP")
    end
    tap("RETURN")
    T.wait(1500)
    T.logged("all-100: the whole list, 200 of 200 on the map, 0 found")
    tap("Q") -- More
    tap("DOWN")
    tap("LEFT") -- a list, from the page itself
    T.wait(500)
    T.logged("all-100: off the map") -- only what is picked
    tap("E")
    tap("DOWN")
    tap("RETURN") -- Clear the Map
    T.wait(1500)
    tap("F4")
end)

T.test("the pad shortcut works in a vehicle, where the game's menu controls are off", function()
    T.fake("PAD::GET_CONTROL_UNBOUND_NORMAL", "f32", 1.0)
    T.wait(250)
    T.fake("PAD::GET_CONTROL_UNBOUND_NORMAL", "f32", 0.0)
    T.logged("R3 is read as INPUT_FRONTEND_RS")
    T.logged("DPAD_DOWN is read as INPUT_SCRIPT_PAD_DOWN")
    T.fake("PAD::GET_CONTROL_UNBOUND_NORMAL", "f32", 1.0) -- and closes it again
    T.wait(250)
    T.fake("PAD::GET_CONTROL_UNBOUND_NORMAL", "f32", 0.0)
    T.wait(250)
end)

T.test("getting in and out of a vehicle is noticed", function()
    T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 7)
    T.wait(1000)
    T.logged("in a vehicle")
    T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 0)
    T.wait(1000)
    T.logged("on foot")
end)

T.test("every theme has every colour", function()
    local LOOK = require("completionist_look")
    for _, c in ipairs(LOOK.choices) do
        LOOK.use(c[1])
        for _, k in ipairs({ "panel", "head", "accent", "ink", "good", "gold", "text", "soft", "track", "line" }) do
            T.equal(#LOOK.colours[k], 4)
        end
    end
    LOOK.use("vice")
end)

T.test("translations keep the space after a colon", function()
    for _, lang in ipairs({ "es", "ro", "de" }) do
        for en, text in pairs(require("completionist_lang_" .. lang)) do
            if string.sub(en, -2) == ": " then
                T.equal(string.sub(text, -2), ": ", lang .. ": " .. en)
            end
        end
        T.wait(50)
    end
end)
