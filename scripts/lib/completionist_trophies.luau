--!strict
-- The game's 55 trophies (achievements on PC) as a page. The ones the game keeps a count for fill in by themselves;
-- the others are ticked by hand, because the game does not tell a mod which ones you have.
-- What to do is in our own words. Story ones only say the chapter, so that nothing is given away.

local trophies = {}

-- Each: id, name, grade, hint, then what is counted (if anything) and the list of spots that goes with it.
-- of: how many. stat: the game's own count. pct: a line of the 100% list, as a percentage of `of`.
local ALL: { any } = {
    { "platinum", "Vice Got a Price!", "platinum", "Get all the other trophies.", of = 54, count = "others" },
    -- counted by the game
    { "hundred", "A Long Road", "gold", "Reach 100% on the game's Progress pages.", of = 100, count = "overall" },
    { "stunts", "Cunning Stunts", "silver", "Do 250 different stunts: jumps, base jumps, bridges and knife flights.", of = 250, stat = { "uniquestuntscompleted", "totalstunts" }, cat = "jump" },
    { "waink", "You WAiNKer!", "silver", "Scan 100 places with the WAiNK app.", of = 100, pct = "wainklocations", cat = "waink" },
    { "ranges", "The Shootist", "silver", "Win all 42 gold medals at the shooting ranges.", of = 42, stat = { "shootingrangegoldmedals" }, cat = "range" },
    { "cards", "Don't Touch My Deck", "silver", "Complete 3 sets of trading cards, with every colour of each card.", of = 3, count = "sets", cat = "card" },
    { "vaults", "Maximum Withdrawal", "silver", "Rob the vaults of 5 big banks, and get away each time.", of = 5, stat = { "robbedvaultsunique" }, cat = "bank" },
    { "vehicles", "Whip It Good", "bronze", "Discover 100 vehicles. Scanning them with WAiNK counts too.", of = 100, stat = { "studied", 722622767 }, cat = "vehicle" },
    { "challenges", "One Last Thing", "bronze", "Complete 50 of the game's challenges.", of = 50, stat = { "challengescompleted" } },
    { "races", "Earn Cash, Not Kudos", "bronze", "Win 20 different races.", of = 20, stat = { "uniqueraceswon" }, cat = "race" },
    { "meditate", "Positive Mental Attitude", "bronze", "Meditate at every spot, as Jason and as Lucia. Stuck at 17? You missed the balcony in chapter 1: tick this by hand.", of = 18, stat = { "uniquemeditations" }, cat = "sit" },
    { "bills", "Dime on the Dollar", "bronze", "Earn $250,000 by selling marked bills to fences.", of = 250000, stat = { "lifetimemoneyearned", "soldcash" }, money = true },
    -- over time
    { "strangers", "Strangers & Freaks", "silver", "Finish the missions of 8 different strangers. Not every stranger counts. Do Yago's soon after chapter 3 starts: they may run out." },
    { "drones", "Top Fun", "bronze", "Win a drone trial at each of the 14 places.", cat = "drone" },
    { "gangs", "Pest Control", "bronze", "Rob one illegal operation of each of the 9 gangs.", cat = "gang" },
    { "garages", "Little Boxes", "bronze", "Buy all 8 garages that are for sale.", cat = "garage" },
    { "activities", "Master of None", "bronze", "Do each of the 9 kinds of activities once. Win the race, and score in basketball." },
    { "shopping", "Treat Yo Self", "bronze", "Spend $100,000 in shops." },
    { "scooter", "On the Spot", "bronze", "Register 10 vehicles in the Scooter Bros app." },
    { "profile", "Actions Speak Louder", "bronze", "Do 500 things that change your Criminal Profile. They add up as you play." },
    { "strength", "Personal Best", "bronze", "Have Strength at its maximum for Jason and for Lucia at the same time." },
    { "map", "The Goodtime State", "bronze", "Uncover the whole map." },
    -- once
    { "arcade", "Stick Fiddler", "bronze", "Finish every level of one arcade game. Its extra challenges are not needed.", cat = "arcade" },
    { "cal", "Baited My Tackle", "bronze", "Beat Cal in a fishing challenge." },
    { "stars", "Hot Together", "bronze", "Get away from 4 wanted stars together with your partner." },
    { "shops", "Retail Therapy", "bronze", "Rob 3 shops in a row with your partner, and do not lose the police in between." },
    { "focus", "Gunslinger", "bronze", "Take down 5 enemies in one Combat Focus." },
    { "jewelry", "Sneakthief", "bronze", "Rob a jewelry store without being noticed." },
    { "truck", "A Classic Blitz Play", "bronze", "Rob an armored truck and get away." },
    { "airliner", "Catch Me If You Can", "bronze", "Steal a passenger plane at a gate of the airport, and fly away with it." },
    { "tank", "Challenging Tank", "bronze", "Steal a Rhino tank at Mile Zero Air Station, and fire at enemies with it." },
    { "martini", "In The Beginning...", "bronze", "Drink an Apple Martini at the rooftop bar of the Ocean View, in Ocean Beach." },
    { "showroom", "Capital Offense", "bronze", "Drive the blue Banshee out through the showroom window in the south of Vice City. You need the Key Cloner from chapter 3." },
    { "bowling", "Let's Go Bowling", "bronze", "Take all 3 valuables at Kingpin Bowling in Port Gellhorn, then lose the police." },
    { "kicks", "Ten Pin", "bronze", "Kick 10 people from a bike in one minute." },
    { "payday", "Bad Luck, I Guess", "bronze", "As Lucia and alone, rob the Payday Loans in Little Cuba again and get away on foot. After the mission Credit Check. Some guides are not sure about this one." },
    { "ufo", "The Truth Is Out There", "bronze", "See the UFO near the Starlet Motel, alone and after 2 at night: walk the woman back to her car. It is not there every time." },
    -- people
    { "bret", "Fair Game", "bronze", "Hunt one of the unique animals for Bret." },
    { "andy", "Road to Rehabilitation", "bronze", "Finish Andy's missions, as Lucia." },
    { "billy", "The Lone Rider", "bronze", "Finish Billy's missions." },
    { "kenton", "This Was No Boat Accident", "bronze", "Finish Kenton's last mission, as Jason. A few of the treasures come first." },
    { "randy", "Supply & Demand", "bronze", "Finish Randy's missions: deliver the cars on the wish list." },
    { "tyrone", "Spin On This!", "bronze", "Destroy Kitty Litter labs until Tyrone's last mission opens, and finish it, as Jason.", cat = "kitty" },
    -- the story
    { "s01", "Just Like Paradise", "bronze", "Comes with the first mission." },
    { "s02", "Paradise Lost", "bronze", "Finish chapter 1 of the story." },
    { "s03", "T**s Ass Drug Money", "bronze", "Finish chapter 2 of the story." },
    { "s04", "Vice City, Baby!", "bronze", "Finish chapter 3 of the story." },
    { "s05", "Top Of The World, Ma", "bronze", "Finish chapter 4 of the story." },
    { "s06", "Trust", "bronze", "Comes with the story, in chapter 2. You cannot miss it." },
    { "s07", "Break the Bank", "bronze", "Comes with the story, in chapter 3. You cannot miss it." },
    { "s08", "Family Matters", "bronze", "Comes with the story, in chapter 4. You cannot miss it." },
    { "s09", "DWNFALL", "bronze", "Comes with the story, in chapter 4. You cannot miss it." },
    { "s10", "Hi-Jacked", "bronze", "Comes with the story, in chapter 4. You cannot miss it." },
    { "s11", "Snow Storm", "bronze", "Comes with the story, in chapter 5. You cannot miss it." },
    { "s12", "You Gotta Know When to Get Off", "gold", "Finish the story." },
}

trophies.tints = { platinum = { 158, 204, 255, 1 }, gold = { 255, 206, 84, 1 }, silver = { 190, 194, 208, 1 }, bronze = { 214, 140, 86, 1 } } :: { [string]: { number } }
-- The colour of a grade; darker on a light background.
function trophies.tint(grade: string, light: boolean): { number }
    local c = trophies.tints[grade]
    return if light then { c[1] * 0.68, c[2] * 0.68, c[3] * 0.68, 1 } else c
end
trophies.page = { name = "Trophies", lines = {} :: { any } }
trophies.done = 0
for i, t in ipairs(ALL) do
    trophies.page.lines[i] = { trophy = "trophy:" .. t[1], name = t[2], grade = t[3], hint = t[4], of = t.of, count = t.count, stat = t.stat,
        share = t.pct, money = t.money, cat = t.cat, value = "", done = false }
    ALL[i] = false
end

-- The menu's side (set by trophies.use): stat (a count of the game's), overall (the game's percentage), found (what is ticked), cards.
local host: any = nil
function trophies.use(menu: any)
    host = menu
end

-- Sets with every card found.
local function sets(): number
    local all: { [string]: boolean } = {}
    for _, s in ipairs(host.cards) do
        local name = string.match(s.note or "", "^Set: ([^.]+)")
        if name ~= nil then
            all[name] = all[name] ~= false and host.found[s.id] == true
        end
    end
    local n = 0
    for _, full in pairs(all) do
        n += if full then 1 else 0
    end
    return n
end

-- Reads the whole page. l.auto: the game itself says it is done, so there is nothing to tick.
function trophies.read()
    local lines = trophies.page.lines
    trophies.done = 0
    for i = #lines, 1, -1 do -- the first one counts the others
        local l = lines[i]
        local n: number? = nil
        if l.count == "others" then
            n = trophies.done
        elseif l.count == "overall" then
            n = host.overall()
        elseif l.count == "sets" then
            n = sets()
        elseif l.share ~= nil then
            local pct = host.stat("totalprogressmade", l.share)
            n = if pct ~= nil then math.floor(pct * l.of / 100 + 0.5) else nil -- as on its own page
        elseif l.stat ~= nil then
            n = host.stat(l.stat[1], l.stat[2], l.stat[3])
        end
        l.auto = n ~= nil and n >= l.of - 0.0001
        l.done = l.auto or host.found[l.trophy] == true
        if l.of ~= nil then
            local got = if l.done then l.of else math.floor(n or 0)
            l.part = math.clamp(got / l.of, 0, 1)
            l.value = if l.money then string.format("$%dk / $%dk", got // 1000, l.of // 1000) elseif l.count == "overall" then string.format("%d%%", got)
                else string.format("%d/%d", got, l.of)
        end
        trophies.done += if l.done then 1 else 0
    end
end

return trophies
