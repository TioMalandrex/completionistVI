local T = require("vise_test")

local SET, SIG = "HUD::_SET_NEW_WAYPOINT_AT_COORD", "f32,f32,f32,i32"

local function tap(k)
    T.press(k)
    T.wait(250)
end

-- from the first spot of an open list: its next view (to find, found, all)
local function view()
    tap("UP")
    tap("RIGHT")
    tap("DOWN")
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
    for _ = 1, 10 do
        tap("DOWN")
    end
    tap("RIGHT") -- Language: English -> Spanish
    T.logged("settings: lang es")
    tap("DOWN")
    tap("RETURN") -- Report a Problem
    T.logged("report: CompletionistVI 1.6.0 on PC")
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
    for _ = 1, 5 do
        tap("Q") -- Map, Sessions, Trophies, More, Extras
    end
    for _ = 1, 3 do
        tap("DOWN")
    end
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
    view()
    view() -- All
    local off, on = T.log_count("by hand, not found: m-"), T.log_count("by hand, found: m-")
    tap("RETURN") -- no place to go to, so accept ticks
    T.equal(T.log_count("by hand, not found: m-"), off + 1)
    tap("RETURN")
    T.equal(T.log_count("by hand, found: m-"), on + 1)
    view() -- To find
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
    view() -- Found
    tap("LEFT")
    T.wait(500)
    T.logged("list-jump: the whole list, 1 of 1 on the map, 1 found")
    view() -- All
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
    view() -- To find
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
    for _ = 1, 5 do
        tap("E") -- Extras, More, Trophies, Sessions, Map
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
    for _ = 1, 3 do
        tap("Q") -- Sessions, Trophies, More
    end
    tap("DOWN")
    tap("LEFT") -- a list, from the page itself
    T.wait(500)
    T.logged("all-100: off the map") -- only what is picked
    for _ = 1, 3 do
        tap("E")
    end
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
    for _, lang in ipairs({ "es", "ro", "de", "pt" }) do
        for en, text in pairs(require("completionist_lang_" .. lang)) do
            if string.sub(en, -2) == ": " then
                T.equal(string.sub(text, -2), ": ", lang .. ": " .. en)
            end
        end
        T.wait(50)
    end
end)

T.test("a trophy is ticked by hand", function()
    tap("Q") -- the menu is open, on Map
    tap("Q") -- Trophies
    for _ = 1, 12 do
        tap("DOWN")
    end
    tap("RETURN") -- Strangers & Freaks
    T.logged("trophy by hand, done: trophy:strangers")
    tap("RETURN")
    T.logged("trophy by hand, not done: trophy:strangers")
    T.equal(#require("completionist_trophies").page.lines, 55)
end)

T.test("every trophy has its own id, a grade and a hint", function()
    local TROPHIES = require("completionist_trophies")
    local seen, grades = {}, { platinum = 0, gold = 0, silver = 0, bronze = 0 }
    for _, l in ipairs(TROPHIES.page.lines) do
        T.equal(seen[l.trophy], nil, l.trophy)
        seen[l.trophy] = true
        grades[l.grade] += 1
        T.equal(#l.hint > 10, true, l.trophy)
        T.equal(TROPHIES.tint(l.grade, false)[4], 1)
    end
    T.equal(table.concat({ grades.platinum, grades.gold, grades.silver, grades.bronze }, " "), "1 2 6 46")
end)

T.test("what is typed is searched, and the matches open as a list", function()
    tap("Q") -- More
    tap("Q") -- Extras
    tap("DOWN")
    tap("RETURN") -- Search
    T.wait(400)
    T.press("K")
    T.wait(600)
    T.equal(T.log_count('search "'), 0) -- one letter is too short
    for _, k in ipairs({ "A", "N", "D", "I" }) do
        T.press(k)
        T.wait(100)
    end
    T.wait(1200)
    T.logged('search "kandi": ')
    T.equal(T.log_count('search "kandi": 0 '), 0)
    local n = T.log_count("settings: ") + T.log_count("trophy by hand")
    T.press("S") -- with C it would be the menu's own shortcut
    T.press("C")
    T.wait(600)
    T.press("BACK")
    T.wait(200)
    T.press("BACK")
    T.wait(900)
    T.press("RETURN")
    T.wait(500)
    T.equal(T.log_count("settings: ") + T.log_count("trophy by hand"), n)
    local off = T.log_count("by hand, not found: c-") -- every card is found since an earlier test
    tap("SPACE")
    T.equal(T.log_count("by hand, not found: c-"), off + 1)
    tap("SPACE") -- the list stays
    T.equal(T.log_count("by hand, not found: c-"), off + 1)
    tap("BACKSPACE") -- back on Extras
    tap("F4")
end)

T.test("Enter right after the last letter still shows the matches", function()
    tap("F4") -- Extras, on Search
    tap("RETURN")
    for _ = 1, 5 do
        T.press("BACK")
        T.wait(60)
    end
    for _, k in ipairs({ "F", "L", "A", "M", "I" }) do
        T.press(k)
        T.wait(60)
    end
    T.press("RETURN")
    T.wait(900)
    T.logged('search "flami": ')
    local n = T.log_count("destination ") + T.log_count("by hand, ")
    tap("SPACE") -- the first match
    tap("SPACE")
    T.equal(T.log_count("destination ") + T.log_count("by hand, ") >= n + 1, true)
    tap("BACKSPACE")
    tap("F4")
end)

T.test("a list folds out under its line, and the rest of the page stays", function()
    tap("F4") -- Extras, on Search
    tap("UP") -- Closest To You
    tap("DOWN")
    tap("DOWN")
    tap("RETURN") -- Ahol Street Art: folds out, on its first spot
    tap("UP") -- Show
    tap("UP") -- Sort
    tap("UP") -- its own line again
    tap("RETURN") -- folds in
    tap("RETURN") -- and out
    for _ = 1, 4 do
        tap("UP")
    end -- Search
    local n = T.log_count("tour of book")
    tap("DOWN")
    tap("RETURN") -- folds in
    tap("DOWN") -- so the next line is Books & Comics
    tap("SPACE")
    T.equal(T.log_count("tour of book"), n + 1)
    tap("SPACE") -- ends it
    tap("RETURN") -- Books & Comics
    for _ = 1, 4 do
        tap("UP")
    end -- the line above
    tap("RETURN") -- opens that one: only one is open at a time
    tap("BACKSPACE") -- folds in
    tap("BACKSPACE") -- closes the menu
    tap("SPACE")
    T.equal(T.log_count("tour of "), T.log_count("tour of flamingo") + n + 1)
    tap("F4")
    tap("UP")
    tap("F4")
end)

T.test("a list is sorted by name, and that is kept", function()
    local SORT = require("completionist_sort")
    local art
    for _, c in ipairs(require("completionist_extra")) do
        art = if c.id == "art" then c else art
    end
    local first
    for i, s in ipairs(art.spots) do
        local l = { name = s[5] or (art.one .. " " .. i), id = s[1], dist = 0, cat = art }
        if first ~= nil then
            local two = { first, l }
            SORT.list(two, art, "name", tostring)
            l = two[1]
        end
        first = l
    end
    tap("F4") -- Extras, on Search
    tap("DOWN")
    tap("RETURN") -- Ahol Street Art
    view()
    view() -- All
    tap("UP")
    tap("UP") -- Sort
    tap("RIGHT")
    T.logged("sorted by name")
    tap("DOWN")
    tap("DOWN")
    local n = T.log_count("destination " .. first.id .. " ")
    tap("RETURN") -- the first one by name becomes the destination
    T.equal(T.log_count("destination " .. first.id .. " "), n + 1)
    tap("RETURN") -- and ends again
    tap("UP")
    tap("RIGHT") -- To find
    tap("UP")
    tap("LEFT") -- only two ways: a piece of art belongs to no set
    T.logged("sorted by near")
    T.equal(T.log_count("sorted by group"), 0)
    tap("BACKSPACE")
    tap("UP")
    tap("F4")
end)

T.test("the orders of lists and pages", function()
    local SORT = require("completionist_sort")
    local function spot(name, dist, note)
        return { id = name .. dist, name = name, dist = dist, note = note, cat = { name = "Safes" } }
    end
    local function names(a)
        local out = {}
        for i, s in ipairs(a) do
            out[i] = s.name
        end
        return table.concat(out, ", ")
    end
    local cards = { spots = { spot("b", 1, "Set: Two. In a safe."), spot("\u{C9}a 10", 2, "Set: One"), spot("Ea 9", 3, "Set: Two"), spot("a", 4, "Set: One") } }
    T.equal(table.concat(SORT.choices(cards), " "), "near name group")
    local list = table.clone(cards.spots)
    SORT.list(list, cards, "near", tostring)
    T.equal(names(list), "b, \u{C9}a 10, Ea 9, a")
    SORT.list(list, cards, "name", tostring)
    T.equal(names(list), "a, b, Ea 9, \u{C9}a 10")
    SORT.list(list, cards, "group", tostring)
    T.equal(names(list), "\u{C9}a 10, a, b, Ea 9")
    T.equal(SORT.name("group", cards, function(s)
        return if s == "Set: " then "Conjunto: " else s
    end), "Conjunto")
    T.equal(table.concat(SORT.choices({ spots = { { nowhere = true, name = "x" } } }), " "), "name")
    T.equal(table.concat(SORT.choices({ spots = {} }), " "), "name")
    T.equal(table.concat(SORT.choices({ mixed = true, spots = list }), " "), "near name group")
    local page = { lines = { { name = "Closest To You", cat = "near" }, { name = "Search", action = "search" }, { name = "C", part = 0.2 }, { name = "A", part = 1, done = true },
        { name = "B", part = 0.7 }, { name = "D" } } }
    SORT.page(page, "plain", tostring)
    T.equal(names(page.lines), "Closest To You, Search, C, A, B, D")
    SORT.page(page, "done", tostring)
    T.equal(names(page.lines), "Closest To You, Search, B, C, D, A")
    SORT.page(page, "name", tostring)
    T.equal(names(page.lines), "Closest To You, Search, A, B, C, D")
    SORT.page(page, "plain", tostring)
    T.equal(names(page.lines), "Closest To You, Search, C, A, B, D")
end)

T.test("letters with marks are found without them", function()
    local SEARCH = require("completionist_search")
    T.equal(SEARCH.plain("Vice City Club de F\u{FA}tbol"), "vice city club de futbol")
    T.equal(SEARCH.plain("\u{C9}COLE \u{E7}a \u{F1}"), "ecole ca n")
end)

T.test("a shortcut leads to the closest spot, then to the next one", function()
    tap("F4")
    tap("E")
    tap("E")
    tap("E")
    tap("E")
    tap("E") -- Extras, More, Trophies, Sessions, Map, Settings
    tap("DOWN")
    tap("DOWN")
    tap("DOWN") -- Nearest: Controller
    for _ = 1, 9 do
        if T.log_count("settings: near_pad sticks") > 0 then
            break
        end
        tap("RIGHT")
    end
    T.equal(T.log_count("settings: near_pad down"), 0) -- those are the menu's own buttons
    tap("UP")
    tap("RIGHT") -- Nearest: Keyboard, F3
    T.logged("settings: near_key F3")
    tap("RIGHT") -- not F4: that opens the menu
    T.logged("settings: near_key F6")
    T.equal(T.log_count("settings: near_key F4"), 0)
    tap("F6") -- not while the menu is open
    T.equal(T.log_count("closest: "), 0)
    tap("F4")
    T.fake("MAP::IS_WAYPOINT_ACTIVE", "b", false)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", -820, -555, 0)
    T.wait(1000)
    tap("F6")
    T.equal(T.log_count("closest: "), 1)
    follow()
    tap("F6")
    T.equal(T.log_count("closest: "), 2)
    follow()
    local c = T.calls(SET, SIG)
    T.equal(c[#c][1] ~= c[#c - 1][1] or c[#c][2] ~= c[#c - 1][2], true)
    local function far(p)
        return math.sqrt((p[1] + 820) ^ 2 + (p[2] + 555) ^ 2)
    end
    T.equal(far(c[#c]) >= far(c[#c - 1]), true)
    T.pad_hold("LS")
    T.pad_hold("RS")
    T.wait(300)
    T.pad_release("LS")
    T.pad_release("RS")
    T.wait(300)
    T.equal(T.log_count("closest: "), 3)
    tap("F4") -- Settings, on Nearest: Keyboard
    tap("DOWN")
    tap("RIGHT") -- Off
    tap("RIGHT") -- not Down, that is the menu's: Up
    T.logged("settings: near_pad up")
    tap("UP")
    tap("F4")
    T.pad_hold("DPAD_UP") -- running forward, then a look behind
    T.wait(200)
    T.pad_hold("RS")
    T.wait(300)
    T.equal(T.log_count("closest: "), 3)
    T.pad_release("DPAD_UP")
    T.wait(200)
    T.pad_hold("DPAD_UP") -- the stick first, then the D-pad
    T.wait(300)
    T.pad_release("DPAD_UP")
    T.pad_release("RS")
    T.wait(300)
    T.equal(T.log_count("closest: "), 4)
end)

T.test("a list open on the Sessions page closes when its line goes", function()
    T.fake("STATS::STAT_ID_GET_FLOAT", "b", true) -- the test tool gives 0 for every count
    T.wait(6000)
    T.logged("session: from 0.0%")
    tap("F4") -- Settings
    for _ = 1, 5 do
        tap("Q")
    end -- Extras
    for _ = 1, 3 do
        tap("DOWN")
    end
    tap("RETURN") -- Books & Comics
    view()
    view() -- All
    for _ = 1, 3 do
        tap("DOWN")
    end
    tap("SPACE") -- the fourth one
    T.logged("by hand, found: book")
    tap("BACKSPACE")
    T.wait(6000) -- the session counts now and then
    for _ = 1, 3 do
        tap("E")
    end -- Sessions
    for _ = 1, 3 do
        tap("DOWN")
    end
    tap("RETURN") -- +1 Books & Comics
    for _ = 1, 3 do
        tap("DOWN")
    end
    local n = T.log_count("by hand, not found: book")
    tap("SPACE")
    T.equal(T.log_count("by hand, not found: book"), n + 1)
    T.wait(6000) -- nothing went up any more: the line goes
    tap("UP")
    tap("DOWN")
    T.equal(T.log_count("update failed"), 0)
    T.equal(T.log_count("hud failed"), 0)
    tap("BACKSPACE")
end)

T.test("another save soon after, and ticks from the other copy, are not this session's", function()
    local SESSION = require("completionist_session")
    local time = 1800000000
    local lines = { ["c:card"] = { name = "Trading Cards", hint = "x", cat = "card" } }
    local function start()
        SESSION.again()
        SESSION.use({ L = tostring, F = string.format, log = function() end, keep = vise.storage.set, now = function()
            return time
        end, tracked = lines })
    end
    local function play(from, spots)
        for i = 0, 30 do
            time += 5
            SESSION.look(5, from + i / 100, spots + i, { ["c:card"] = spots + i })
        end
    end
    vise.storage.remove("sessions")
    start()
    play(40, 60)
    SESSION.save()
    time += 120
    start() -- two minutes later, a new game
    play(1, 0)
    local page = {}
    SESSION.fill(page)
    T.equal(page[3].value, "30")
    T.equal(page[2].value, "1.0% \u{2192} 1.3%")
    T.equal(page[5].value, "30 found, 2 min") -- the one before is kept as it was
    SESSION.imported()
    time += 5
    SESSION.look(5, 1.3, 130, { ["c:card"] = 130 })
    SESSION.fill(page)
    T.equal(page[3].value, "30")
    T.equal(page[4].value, "+30")
    SESSION.look(5, 1.3, 131, { ["c:card"] = 131 })
    SESSION.fill(page)
    T.equal(page[3].value, "31")
    vise.storage.remove("sessions")
end)

T.test("what is found in a session is kept, also when the mod starts again", function()
    local SESSION = require("completionist_session")
    T.fake("STATS::STAT_ID_GET_FLOAT", "b", true) -- the test tool gives 0 for every count
    T.wait(6000)
    T.logged("session: from 0.0%")
    local time, kept = 1800000000, nil
    local lines = { ["c:card"] = { name = "Trading Cards", hint = "x", cat = "card" }, ["p:story"] = { name = "Story", hint = "y" } }
    local function start()
        SESSION.use({ L = function(s)
            return s
        end, F = string.format, log = function() end, keep = vise.storage.set, now = function()
            return time
        end, tracked = lines })
    end
    vise.storage.remove("sessions")
    SESSION.again() -- as after a start
    start()
    SESSION.look(5, 10, 100, { ["c:card"] = 5, ["p:story"] = 3 })
    for i = 1, 30 do
        time += 5
        SESSION.look(5, 10 + i / 30, 100 + i, { ["c:card"] = 5 + i, ["p:story"] = 3 })
    end
    local page = {}
    SESSION.fill(page)
    T.equal(page[1].value, "2 min")
    T.equal(page[2].value, "10.0% \u{2192} 11.0%")
    T.equal(page[3].value, "30")
    T.equal(page[4].name .. " " .. page[4].value, "Trading Cards +30")
    T.equal(#page, 4)
    SESSION.save()
    kept = vise.storage.get("sessions")
    T.equal(kept, "1800000150|155|30|10.0|11.0|c:card=30")
    SESSION.again()
    time += 300 -- five minutes later: the same session
    start()
    SESSION.look(5, 11, 130, { ["c:card"] = 35, ["p:story"] = 3 })
    SESSION.look(60, 11, 131, { ["c:card"] = 36, ["p:story"] = 3 })
    SESSION.fill(page)
    T.equal(page[3].value, "31")
    T.equal(page[4].value, "+31")
    SESSION.again()
    time += 7200 -- two hours later: a new one
    start()
    SESSION.look(5, 11, 131, { ["c:card"] = 36, ["p:story"] = 3 })
    SESSION.fill(page)
    T.equal(page[3].value, "0")
    T.equal(page[4].name, "2 h ago")
    T.equal(page[4].value, "31 found, 3 min")
    SESSION.look(5, 11, 131, { ["c:card"] = 36, ["p:story"] = 1 }) -- a count went down: another save
    SESSION.look(5, 2, 131, { ["c:card"] = 36, ["p:story"] = 1 })
    SESSION.fill(page)
    T.equal(page[1].value, "-")
    vise.storage.remove("sessions")
end)

T.test("the progress box hides when the game says so", function()
    T.fake("CAMERA::IS_SCREEN_FADED_OUT", "b", true)
    T.wait(1000)
    T.logged("progress box: hidden, a fade")
    T.fake("CAMERA::IS_SCREEN_FADED_OUT", "b", false)
    local n = T.log_count("progress box: can be seen")
    T.wait(1000)
    T.equal(T.log_count("progress box: can be seen"), n + 1)
end)

T.test("more ticks than fit in one text come over and are saved", function()
    local before = T.log_count("ticks brought over")
    local piece, size, sent, pieces = {}, 0, 0, 0
    for _, name in ipairs({ "completionist_data", "completionist_extra", "completionist_activities" }) do
        for _, cat in ipairs(require(name) :: any) do
            for _, s in ipairs(cat.spots) do
                table.insert(piece, s[1])
                size += #s[1] + 1
                sent += 1
                if size > 3900 then
                    pieces += 1
                    vise.events.emit("completionist_import", table.concat(piece, "\n"))
                    T.wait(600)
                    piece, size = {}, 0
                end
            end
        end
    end
    T.equal(sent > 1500, true)
    T.equal(T.log_count("ticks brought over"), before + pieces)
    T.equal(T.log_count("could not save"), 0)
    T.equal(T.log_count("on_tick handler stopped"), 0)
end)
