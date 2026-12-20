-- The first 20 seconds of a start: the lists of last time are only put back after them.
local T = require("vise_test")

local function tap(k)
    T.press(k)
    T.wait(150)
end
local function view()
    tap("UP")
    tap("RIGHT")
    tap("DOWN")
end

T.test("what is picked right after the start stays, and nothing else comes back", function()
    T.fake("PLAYER::PLAYER_PED_ID", "h", 1)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", -820, -555, 0)
    T.fake("MAP::BLIP_ADD_FOR_RADIUS", "i32", 77)
    T.fake("MAP::GET_BLIP_COORDS", "v3", 5, 5, 0)
    T.wait(2000)
    tap("F3")
    tap("Q")
    tap("Q")
    tap("RETURN") -- everything for 100%
    T.wait(600)
    T.logged("all-100: going on the map")
    tap("E")
    tap("E")
    tap("E")
    tap("DOWN")
    tap("DOWN")
    tap("LEFT") -- gang operations: everything goes off
    T.logged("all-100: off the map")
    tap("E")
    tap("DOWN")
    tap("RETURN")
    view()
    view()
    tap("LEFT") -- all 480 cards
    T.wait(700)
    T.logged("list-card: going on the map, 480")
    tap("BACK")
    for _ = 1, 4 do
        tap("E")
    end
    for _ = 1, 7 do
        tap("DOWN")
    end
    tap("RETURN")
    tap("LEFT") -- all 311 meteorites: the cards have to go
    T.wait(1000)
    T.logged("list-meteorite: going on the map, 311")
    T.logged("list-card: off the map")
    T.wait(25000)
    T.equal(T.log_count("all-100: going on the map"), 1)
    T.equal(T.log_count("list-card: going on the map"), 1)
    T.equal(T.log_count("list-meteorite: off the map"), 0)
end)

T.test("closing the menu with the controller sets no destination", function()
    local SET, SIG = "HUD::_SET_NEW_WAYPOINT_AT_COORD", "f32,f32,f32,i32"
    tap("BACK")
    T.pad_press("X")
    T.wait(300)
    local n = #T.calls(SET, SIG)
    T.pad_hold("DPAD_UP") -- what the game can make of running forward
    for _ = 1, 2 do -- opened and closed, or the other way round
        T.wait(300)
        T.pad_hold("R3")
        T.wait(50)
        T.pad_hold("DPAD_DOWN")
        T.wait(120)
        T.pad_release("DPAD_DOWN")
        T.wait(60)
        T.pad_release("R3")
        T.wait(1000)
    end
    T.pad_release("DPAD_UP")
    T.wait(300)
    T.equal(#T.calls(SET, SIG), n)
end)

T.test("in a vehicle, one press of the shortcut opens the menu once", function()
    local function forget() -- all calls, fakes and held buttons; he stays in the vehicle
        T.reset()
        T.fake("PLAYER::PLAYER_PED_ID", "h", 1)
        T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 5)
    end
    -- With the menu open in a vehicle, the stick is handed back to the shortcut every tick.
    local function open(): boolean
        forget()
        T.wait(900) -- the menu fades out
        forget()
        T.wait(60)
        return #T.calls("PAD::ENABLE_CONTROL_ACTION") > 0
    end
    tap("F3") -- closes the menu
    T.equal(open(), false)
    for _, wanted in ipairs({ true, false, true }) do -- opens, closes, opens
        T.pad_hold("R3")
        T.wait(100)
        T.pad_hold("DPAD_DOWN")
        T.wait(200)
        T.pad_release("DPAD_DOWN")
        T.wait(200)
        T.pad_hold("DPAD_DOWN") -- the game says it once more when the button is let go
        T.wait(40)
        T.pad_release("DPAD_DOWN")
        T.wait(40)
        T.equal(open(), wanted)
    end
    -- The open menu switches D-pad down off for the game. With the stick held it is back on: the shortcut needs it to close.
    local function down_is_back(): boolean
        for _, c in ipairs(T.calls("PAD::ENABLE_CONTROL_ACTION", "i32,u32,b")) do
            if c[2] == vise.joaat("INPUT_INTERACT_OPTION2") then
                return true
            end
        end
        return false
    end
    T.equal(down_is_back(), false)
    T.pad_hold("R3")
    T.wait(100)
    T.equal(down_is_back(), true)
    T.reset()
    tap("F3")
    T.wait(1500)
end)

T.test("the nearest shortcut does not open the phone", function()
    -- Is the phone button switched off with these buttons held? (The menu is closed: nothing else is.)
    local function off(...: string): boolean
        T.reset() -- forgets the calls so far, and lets go of every button
        for _, button in ipairs({ ... }) do
            T.pad_hold(button)
        end
        T.wait(100)
        local calls = T.calls("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b")
        for _, c in ipairs(calls) do
            T.equal(c[2], vise.joaat("INPUT_PHONE"))
        end
        return #calls > 0
    end
    T.equal(off(), false) -- the phone works as always
    T.equal(off("DPAD_UP"), false)
    T.equal(off(), false)
    T.equal(off("R3"), true) -- before up is pressed
    T.equal(off("R3", "DPAD_UP"), true)
    T.equal(off("DPAD_UP"), true) -- up is still down
    T.wait(100)
    off()
    T.equal(off(), false)
end)
