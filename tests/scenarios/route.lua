-- How to get there: on foot nearby, by flight further away, by boat to another continent; the arrow leads leg
-- by leg.
START()
STATE.player.wx, STATE.player.wy = -8840, 480      -- at Stormwind's flight master
STATE.player.level = 30
STATE.taxiCurrent = 2
EVENT("TAXIMAP_OPENED")   -- (the flight masters you know are learned at one)
EVENT("TAXIMAP_CLOSED")
OPEN()
local function Modes()
    local r = ZNS.Route.Current()
    if not r then return "none" end
    local out = {}
    for _, leg in ipairs(r.legs) do out[#out + 1] = leg.mode end
    return table.concat(out, ",")
end
local gu, gv = ZNS.Geo.ToWorld(1429, 0.42, 0.65)
ZNS.Route.To(gu, gv, "Villadorada")
OUT("goldshire: " .. Modes())
local iu, iv = ZNS.Geo.FromYards(0, -4821, -1155)
ZNS.Route.To(iu, iv, "Forjaz")
OUT("ironforge: " .. Modes() .. ", arrow " .. tostring(ZNS.Arrow.Target() and ZNS.Arrow.Target().name))
local du, dv = ZNS.Geo.FromYards(1, 9950, 2280)   -- Darnassus
ZNS.Route.To(du, dv, "Darnassus")
local r = ZNS.Route.Current()
OUT(("darnassus: %s, %s"):format(Modes(), r and ZNS.Duration(r.seconds) or "-"))
-- the first leg's end reached: the next
local first = r.legs[1]
STATE.player.wx, STATE.player.wy = first.to.x, first.to.y
ZNS.Route.Check()
OUT(("step after reaching the first: %d, panel rows %d"):format(ZNS.Route.Current().step, #r.legs))
ZNS.Route.Clear()
OUT("cleared: " .. tostring(ZNS.Route.Current() == nil and ZNS.Arrow.Target() == nil))
-- Forever's boats: Southshore is a stop of the Menethil boat (one way round: Menethil, Southshore, Auberdine),
-- and Stormwind's harbour sails to Auberdine
-- the dock the boat leaves from, to the nearest 50 yards (a new build may move a dock a little)
local function BoatFrom()
    for _, leg in ipairs(ZNS.Route.Current().legs) do
        if leg.mode == "boat" then
            return ("%d,%d"):format(math.floor(leg.from.x / 50 + 0.5) * 50, math.floor(leg.from.y / 50 + 0.5) * 50)
        end
    end
end
STATE.player.wx, STATE.player.wy = -1090, -560
local au, av = ZNS.Geo.FromYards(1, 6420, 830)
ZNS.Route.To(au, av, "Auberdine")
OUT(("southshore to auberdine: %s, boat from %s"):format(Modes(), tostring(BoatFrom())))
STATE.player.wx, STATE.player.wy = -8640, 1330
ZNS.Route.To(au, av, "Auberdine")
OUT(("stormwind harbor to auberdine: %s, boat from %s"):format(Modes(), tostring(BoatFrom())))
ZNS.Route.Clear()
STATE.player.wx, STATE.player.wy = first.to.x, first.to.y
-- a new character, no flight master's map seen yet: no flights in the way (the client marks none unknown)
ZNS.char.flights = nil
ZNS.Route.To(iu, iv, "Forjaz")
OUT("no flights known: " .. Modes())
ZNS.Route.Clear()
-- your hearthstone, home in Ironforge: from Goldshire, home is the way; on its cooldown, the Deeprun Tram
STATE.player.wx, STATE.player.wy = -9460, 60
STATE.bind, STATE.items = "Forjaz", { [6948] = 1 }
local home = ZNS.Route.Home()
OUT("home: " .. tostring(home and ZNS.Geo.ZoneAt(ZNS.Geo.FromYards(home.instance, home.x, home.y))))
ZNS.Route.To(iu, iv, "Forjaz")
OUT("hearthstone: " .. Modes() .. "; " .. ZNS.Arrow.Target().name)
STATE.cooldowns = { [6948] = { GetTime() - 600, 3600 } }
ZNS.Route.To(iu, iv, "Forjaz")
OUT("hearthstone on cooldown: " .. Modes())
-- a mage with Teleport: Ironforge (home elsewhere)
STATE.bind, STATE.spells = "Villadorada", { [3562] = true }
ZNS.Route.To(iu, iv, "Forjaz")
OUT("teleport: " .. Modes() .. "; " .. ZNS.Arrow.Target().name)
-- landed: the next leg
STATE.player.wx, STATE.player.wy = -4600, -900
ZNS.Route.Check()
OUT("after the teleport: step " .. ZNS.Route.Current().step)
ZNS.Route.Clear()
STATE.bind, STATE.items, STATE.spells, STATE.cooldowns = nil, nil, nil, nil
OUT("errors " .. #STATE.errors)
