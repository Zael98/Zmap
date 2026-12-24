-- Whose flight masters are on the map: yours and the neutral ones, the other faction's only when asked for, and the two
-- of Nighthaven that only druids can use; for a warrior and a druid of each faction.
START()
OPEN()
DRAG(0.5, 0.5, 0.52, 0.52)
ZNS.Map.SetView(ZNS.Geo.W / 2, ZNS.Geo.H / 2, 1.5)
FRAMES(5)
STATE.player.level = 60
local P = PROVIDER("flights")
local DRUIDS = { [62] = true, [63] = true }
local side = ZmapFrame.layersPanel
local function Row(key)
    for _, b in ipairs(side.rows) do if b.layer[1] == key then return b end end
end
local function Pin(id) for _, pin in ipairs(P.active) do if pin.id == id then return pin end end end
local function Nighthaven() return ("%s %s"):format(tostring(Pin(62) ~= nil), tostring(Pin(63) ~= nil)) end
local function Lines()
    local n = 0
    for _, w in ipairs(ALL_WIDGETS) do if w.kind == "Line" and w.shown then n = n + 1 end end
    return n
end
for _, who in ipairs({ { "Alliance", "WARRIOR" }, { "Alliance", "DRUID" }, { "Horde", "WARRIOR" }, { "Horde", "DRUID" } }) do
    STATE.player.faction, STATE.player.class = who[1], who[2]
    local mine, other = who[1] == "Alliance" and "A" or "H", who[1] == "Alliance" and "H" or "A"
    ZNS.char.travel = nil
    P:Update()
    local untouched = Nighthaven()
    local wrong = 0
    for mask = 0, 7 do
        local flights, druid, others = mask % 2 == 1, math.floor(mask / 2) % 2 == 1, mask >= 4
        ZNS.SetOpt("flights", flights); ZNS.SetOpt("druidFlights", druid); ZNS.SetOpt("otherFlights", others)
        local shown = P.frame:IsShown()
        if shown ~= flights then wrong = wrong + 1 end
        if Row("druidFlights"):IsShown() ~= flights or Row("otherFlights"):IsShown() ~= flights then wrong = wrong + 1 end
        for id, n in pairs(ZNS.TAXI_NODES) do
            local want = flights and (n[4] ~= other or others) and (not DRUIDS[id] or druid)
            if (Pin(id) ~= nil) ~= want then wrong = wrong + 1 end
        end
    end
    OUT(("%s %s: nighthaven's untouched %s, every combination: wrong %d"):format(who[1], who[2], untouched, wrong))
    -- (all of them on the map now)
    local own, theirs = mine == "A" and 62 or 63, mine == "A" and 63 or 62
    OUT("own: " .. HOVER(Pin(own)))
    OUT("theirs: " .. HOVER(Pin(theirs)))
    local pin = Pin(own)
    pin.scripts.OnEnter(pin)
    local lines = Lines()
    pin.scripts.OnLeave(pin)
    pin.scripts.OnClick(pin, "LeftButton")
    OUT(("where it goes: drawn %s, planned from %s"):format(tostring(lines > 0), tostring(Pin(own).glow.shown)))
end
-- the other faction's: whose it is, no flight from it
STATE.player.faction, STATE.player.class = "Alliance", "WARRIOR"
P:Update()
OUT("orgrimmar's: " .. Pin(23).icon.atlas .. ", " .. HOVER(Pin(23)))
Pin(23).scripts.OnClick(Pin(23), "LeftButton")
OUT("planned from orgrimmar: " .. tostring(Pin(23).glow.shown))

-- the way from Nighthaven to Darnassus: a druid flies, a warrior can not; and the nearest flight master is never that one
ZNS.char.flights = { [27] = true, [49] = true, [26] = true }
STATE.player.wx, STATE.player.wy, STATE.player.inst = 7790, -2400, 1
local u, v = ZNS.Geo.ToWorld(1457, 0.58, 0.42)
for _, class in ipairs({ "DRUID", "WARRIOR" }) do
    STATE.player.class = class
    ZNS.Route.To(u, v, "destino")
    local from = "none"
    for _, leg in ipairs(ZNS.Route.Current().legs) do if leg.mode == "fly" and from == "none" then from = leg.name or leg.from.name end end
    OUT(("%s to darnassus: first flight from %s, nearest %s"):format(class, from, tostring(ZNS.Flights.Nearest())))
    ZNS.Route.Clear()
end
OUT("errors " .. #STATE.errors)
for _, e in ipairs(STATE.errors) do OUT("ERR " .. tostring(e)) end
