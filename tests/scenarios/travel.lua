-- Ways to travel beside the flights: Tanaris - Riverglades by boat, the Deeprun Tram's doors, and the portals that are
-- always there; on the map for those who can take them, and in the way the arrow leads.
START()
OPEN()
ZNS.Map.SetView(ZNS.Geo.W / 2, ZNS.Geo.H / 2, 1.5)
FRAMES(5)
-- how many icons of each kind, and a tooltip
local function Icons()
    PROVIDER("transports"):Update()
    FRAMES(3)
    local n = { boat = 0, zeppelin = 0, airship = 0, tram = 0, portal = 0 }
    for _, pin in ipairs(PROVIDER("transports").active) do n[pin.kind] = n[pin.kind] + 1 end
    return ("boats %d, zeppelins %d, airships %d, tram %d, portals %d"):format(n.boat, n.zeppelin, n.airship, n.tram, n.portal)
end
STATE.player.raceID = 1
OUT("human: " .. Icons())
local tram
for _, pin in ipairs(PROVIDER("transports").active) do if pin.kind == "tram" then tram = pin end end
OUT("tram: " .. HOVER(tram))
STATE.ctrl = true
PROVIDER("transports"):OnClick(tram, "LeftButton")
STATE.ctrl = false
OUT("ctrl+click on it: arrow " .. tostring(ZNS.Arrow.Target() and ZNS.Arrow.Target().name))
ZNS.Arrow.Clear()

local function Way(uiMapID, x, y)
    local u, v = ZNS.Geo.ToWorld(uiMapID, x, y)
    if not ZNS.Route.To(u, v, "destino") then return "none" end
    local out = {}
    for _, leg in ipairs(ZNS.Route.Current().legs) do out[#out + 1] = leg.mode end
    return table.concat(out, ",")
end
ZNS.char.flights = nil
STATE.player.level, STATE.player.inst = 60, 1
-- from Steamwheedle Port to Krol'dok Stronghold in Riverglades
STATE.player.wx, STATE.player.wy = -6900, -4900
OUT("steamwheedle port to riverglades: " .. Way(2548, 0.3745, 0.373))
-- from the dock of Rut'theran Village up to Darnassus, and down again
STATE.player.wx, STATE.player.wy = 8545, 1010
OUT("rut'theran to darnassus: " .. Way(1457, 0.58, 0.42) .. "; " .. (ZNS.Route.Current().legs[2] and ZNS.Arrow.Target().name or "-"))
STATE.player.wx, STATE.player.wy = 9950, 2280
OUT("darnassus to rut'theran: " .. Way(1438, 0.56, 0.90))
-- from Dalaran to Stormwind: the High Order Skyborne's portal is theirs alone
local x, y = ZNS.Geo.ToYards(0, ZNS.Geo.ToWorld(1416, 0.13, 0.57))
STATE.player.wx, STATE.player.wy, STATE.player.inst = x, y, 0
OUT("dalaran to stormwind, a human: portal " .. tostring(Way(1453, 0.52, 0.80):find("portal") ~= nil))
STATE.player.raceID = 95
OUT("dalaran to stormwind, a high order skyborne: " .. Way(1453, 0.52, 0.80))
OUT("high order skyborne: " .. Icons())
ZNS.Route.Clear()
STATE.player.faction, STATE.player.raceID = "Horde", 2
OUT("orc: " .. Icons())
OUT("errors " .. #STATE.errors)
