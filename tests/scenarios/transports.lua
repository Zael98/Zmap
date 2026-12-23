-- The switches of the groups "Transport" and "Whose transport": each kind by itself, the Alliance's, the Horde's and the
-- neutral ones, the portal of one race, what 1.7.13's one switch left saved, and the panel's groups.
local KINDS = { "boat", "zeppelin", "airship", "tram", "portal" }
local KEYS = { boat = "boats", zeppelin = "zeppelins", airship = "airships", tram = "tram", portal = "portals" }
local loaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "HandyNotes" or loaded(name) end
STATE.player.raceID = 1
ZmapDB = { opt = { transports = false } }
START()
local saved = {}
for _, k in ipairs(KINDS) do saved[#saved + 1] = KEYS[k] .. " " .. tostring(ZNS.Opt(KEYS[k])) end
OUT(("saved by 1.7.13 as off: %s; the old one %s"):format(table.concat(saved, ", "), tostring(ZmapDB.opt.transports)))
for _, k in ipairs(KINDS) do ZNS.SetOpt(KEYS[k], true) end

OPEN()
DRAG(0.5, 0.5, 0.52, 0.52)
local W, H = ZNS.Geo.W, ZNS.Geo.H
ZNS.Map.SetView(W / 2, H / 2, 1.5)
FRAMES(5)
local P = PROVIDER("transports")
local function Count()
    local n = {}
    for _, k in ipairs(KINDS) do n[k] = 0 end
    for _, pin in ipairs(P.active) do n[pin.kind] = n[pin.kind] + 1 end
    return n
end
local function Icons()
    local n, out = Count(), {}
    for i, k in ipairs(KINDS) do out[i] = k .. " " .. n[k] end
    return table.concat(out, ", ")
end
local function Dots()
    local n = 0
    for _, w in ipairs(ALL_WIDGETS) do
        if w.kind == "Texture" and w.parent == PROVIDER("sailings").frame and w.shown and w.parent:IsShown() then n = n + 1 end
    end
    return n
end
-- the sides: whose transports are on the map
local function Set(a, h, n)
    ZNS.SetOpt("alliance", a); ZNS.SetOpt("horde", h); ZNS.SetOpt("neutral", n)
end
local function Whose()
    local n = { A = 0, H = 0, N = 0 }
    for _, pin in ipairs(P.active) do n[pin.faction] = n[pin.faction] + 1 end
    return n
end
local function Standing() return ("%s %s %s"):format(tostring(ZNS.Opt("alliance")), tostring(ZNS.Opt("horde")), tostring(ZNS.Opt("neutral"))) end
local function Sides()
    OUT(("%s, untouched: %s; %s"):format(STATE.player.faction, Standing(), Icons()))
    Set(true, true, true)
    local n = Whose()
    local bad, flights = 0, #PROVIDER("flights").active
    for mask = 0, 7 do
        local on = { A = mask % 2 == 1, H = math.floor(mask / 2) % 2 == 1, N = mask >= 4 }
        Set(on.A, on.H, on.N)
        local n2 = Whose()
        for s in pairs(on) do
            if n2[s] ~= (on[s] and n[s] or 0) or n[s] == 0 then bad = bad + 1 end
        end
        if mask == 0 and Dots() > 0 then bad = bad + 1 end
        if #PROVIDER("flights").active ~= flights then bad = bad + 1 end   -- (these are not theirs to turn off)
    end
    Set(true, true, true)
    OUT(("%s, every combination: wrong %d; all: %s"):format(STATE.player.faction, bad, Icons()))
end
Sides()
local airship = {}
for _, t in ipairs(ZNS.TRANSPORTS) do if t[1] == "airship" then airship[#airship + 1] = t[2] .. " " .. t[3] end end
table.sort(airship)
OUT("airships: " .. table.concat(airship, ", "))

-- every combination of the five: exactly the kinds that are on
local all, wrong = Count(), 0
for mask = 0, 31 do
    local bit, on = mask, {}
    for _, k in ipairs(KINDS) do
        on[k] = bit % 2 == 1
        bit = math.floor(bit / 2)
        ZNS.SetOpt(KEYS[k], on[k])
    end
    local n = Count()
    for _, k in ipairs(KINDS) do if n[k] ~= (on[k] and all[k] or 0) then wrong = wrong + 1 end end
    if (Dots() > 0) ~= (on.boat or on.zeppelin or on.airship) then wrong = wrong + 1 end
end
OUT("each switch: wrong " .. wrong)
local every = Dots()
for _, k in ipairs(KINDS) do ZNS.SetOpt(KEYS[k], k == "zeppelin") end
local names, seen, sample = {}, {}, nil
for _, pin in ipairs(P.active) do
    sample = sample or pin
    for _, t in ipairs(ZNS.TRANSPORTS) do
        if t[1] == "zeppelin" and ZNS.Name(t[6]) == pin.route and not seen[t[3]] then
            seen[t[3]] = true
            names[#names + 1] = t[3]
        end
    end
end
table.sort(names)
local on = Dots()
ZNS.SetOpt("zeppelins", false)
OUT(("lines: zeppelins on %s, off %d, of others left %s"):format(tostring(on > 0), Dots(), tostring(every > on)))
OUT("zeppelins on the map: " .. table.concat(names, ", "))
ZNS.SetOpt("zeppelins", true)
local tip = HOVER(P.active[1])
for _, k in ipairs(KINDS) do ZNS.SetOpt(KEYS[k], k == "boat") end
local other = false
for _, pin in ipairs(P.active) do if pin.faction == "H" then other = true end end
OUT(("tooltips: zeppelin %s; boat: other's %s"):format(tip, tostring(other)))
for _, k in ipairs(KINDS) do ZNS.SetOpt(KEYS[k], true) end

local side = ZmapFrame.layersPanel
STATE.player.faction, STATE.player.raceID = "Horde", 2
ZNS.char.travel = nil   -- (another character)
P:Update()
Sides()
STATE.player.faction, STATE.player.raceID = "Alliance", 1
P:Update()
OUT("the choice is the character's: account " .. tostring(ZmapDB.opt.horde == nil and ZmapDB.opt.alliance == nil) .. ", character " .. Standing())

-- the way from Undercity's zeppelin tower to Orgrimmar, with the zeppelins on the map: not by them
STATE.player.level = 60
ZNS.char.flights = nil
STATE.player.wx, STATE.player.wy, STATE.player.inst = 2063, 235, 0
ZNS.Route.To(ZNS.Geo.FromYards(1, 1361, -4631), select(2, ZNS.Geo.FromYards(1, 1361, -4631)), "destino")
local clean = ZNS.Route.Current() ~= nil
for _, leg in ipairs(ZNS.Route.Current() and ZNS.Route.Current().legs or {}) do if leg.mode == "zeppelin" then clean = false end end
OUT("the way never takes the other faction's: " .. tostring(clean))
ZNS.Route.Clear()

-- the portal only the High Order Skyborne can take: on their map, on another's when asked for, and never in another's way
local function RacePortal()
    for _, pin in ipairs(P.active) do if pin.portal and pin.portal.race then return pin end end
end
local function Row(key)
    for _, b in ipairs(side.rows) do if b.layer[1] == key then return b end end
end
for _, who in ipairs({ { "Alliance", 95, "high order" }, { "Alliance", 1, "human" }, { "Horde", 2, "orc" } }) do
    STATE.player.faction, STATE.player.raceID = who[1], who[2]
    ZNS.char.travel = nil
    ZNS.Fire("ZMAP_OPTION", "racePortal")
    local before, offered = RacePortal() ~= nil, Row("racePortal"):IsShown()
    ZNS.SetOpt("alliance", true)
    ZNS.SetOpt("racePortal", true)
    local tooltip = RacePortal() and HOVER(RacePortal()) or "none"
    ZNS.SetOpt("portals", false)
    local without, row = RacePortal() ~= nil, Row("racePortal"):IsShown()
    ZNS.SetOpt("portals", true)
    ZNS.SetOpt("racePortal", false)
    OUT(("skyborne portal, %s: there %s, offered %s, without portals %s %s, turned off %s, can take %d; %s"):format(who[3], tostring(before),
        tostring(offered), tostring(without), tostring(row), tostring(RacePortal() ~= nil), #ZNS.Portals(), tooltip))
end
STATE.player.faction, STATE.player.raceID = "Alliance", 1
ZNS.char.travel = nil
ZNS.Fire("ZMAP_OPTION", "racePortal")

-- the panel: each group in one piece, and what is in these
local groups, count, inside, last, once = {}, {}, {}, nil, true
for _, b in ipairs(side.rows) do
    if b:IsShown() then
        local g = b.layer.group
        inside[g] = inside[g] or {}
        table.insert(inside[g], b.layer[1])
        if g ~= last then
            groups[#groups + 1] = g
            if count[g] then once = false end
            count[g], last = true, g
        end
    end
end
OUT(("groups: %s, each once %s"):format(table.concat(groups, " "), tostring(once)))
OUT(("flights: %s; transport: %s; whose: %s"):format(table.concat(inside.LAYER_GROUP_FLIGHTS, " "),
    table.concat(inside.LAYER_GROUP_TRANSPORT, " "), table.concat(inside.LAYER_GROUP_SIDES, " ")))
local where
for _, b in ipairs(side.rows) do if b.layer[1] == "dungeons" then where = b.layer.group end end
OUT(("pins: %s; dungeons in %s"):format(table.concat(inside.LAYER_GROUP_PINS, " "), where))
OUT("errors " .. #STATE.errors)
for _, e in ipairs(STATE.errors) do OUT("ERR " .. tostring(e)) end
