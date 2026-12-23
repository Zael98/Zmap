-- Boats, zeppelins and airships: the way each sails (from the client's tables, Data/Places.lua)
-- and an icon at each dock. The Alliance's, the Horde's and the neutral ones, as the options say (the route planner only
-- takes your faction's and the neutral ones). Also the Deeprun Tram's two doors and the portals that are there for good.
-- Each kind has its own option, and so has the portal only one race can take.
local _, ns = ...
local L, Geo = ns.L, ns.Geo

local P = ns.Pins.New("transports", { land = true, level = 35, size = 20, minZoom = 1.3 })

local ICONS = { boat = "Interface\\Icons\\INV_AllianceShipMount", zeppelin = "Interface\\Icons\\INV_HordeZeppelinMount",
    airship = "Interface\\Icons\\INV_AllianceShipMount", tram = "Interface\\Icons\\Trade_Engineering",
    portal = "Interface\\Icons\\Spell_Arcane_PortalDarnassus" }
local KINDS = { boat = "BOAT", zeppelin = "ZEPPELIN", airship = "AIRSHIP", tram = "TRAM", portal = "PORTAL" }
local SIDES = { A = "alliance", H = "horde", N = "neutral" }
local OPTIONS = { boat = "boats", zeppelin = "zeppelins", airship = "airships", tram = "tram", portal = "portals" }

-- Portals that are always there (the client's tables have none: Dalaran's is where QuestieDB has it, the others where the
-- original game has them): { faction, from = { uiMapID, x, y } (percent), to = { ... }, both = it goes back too, race =
-- its ID (only theirs), icon (else the kind's), names in the data's languages }
local PORTALS = {
    { "A", from = { 1438, 55.9, 89.7 }, to = { 1457, 30.4, 41.5 }, both = true,
        names = { "Rut'theran Village - Darnassus", "Aldea Rut'theran - Darnassus", "Aldea Rut'theran - Darnassus", "Rut'theran - Darnassus", "Rut'theran - Darnassus", "Vila de Rut'theran - Darnassus", nil, "Деревня Рут'теран - Дарнасс", "루테란 마을 - 다르나서스", "鲁瑟兰村 - 达纳苏斯", "魯瑟蘭村 - 達納蘇斯" } },
    -- the High Order Skyborne's, from Dalaran; there is none back
    { "A", from = { 1416, 12.04, 56.21 }, to = { 1453, 49.1, 87 }, race = ns.HIGH_ORDER, icon = "Interface\\Icons\\Spell_Arcane_PortalStormWind",
        names = { "Dalaran - Stormwind City", "Dalaran - Ciudad de Ventormenta", "Dalaran - Ciudad de Ventormenta", "Dalaran - Stormwind", "Dalaran - Hurlevent", "Dalaran - Ventobravo", nil, "Даларан - Штормград", "달라란 - 스톰윈드", "达拉然 - 暴风城", "達拉然 - 暴風城" } },
}

local function Mine(faction)
    local f = UnitFactionGroup("player")
    return faction == "N" or (faction == "A" and f == "Alliance") or (faction == "H" and f == "Horde")
end

-- one of these is on the map
local function Wanted(kind, faction)
    return ns.Opt(OPTIONS[kind]) and ns.Opt(SIDES[faction])
end

local function OfRace(p) return not p.race or p.race == select(3, UnitRace("player")) end

-- the portals `wanted` says yes to: { { name, both, from, to, data }, ... }, each end { instance, yards north, yards west }
local function Portals(wanted)
    local out = {}
    local function Yards(p)
        local instance = Geo.Instance(p[1])
        return { instance, Geo.ToYards(instance, Geo.ToWorld(p[1], p[2] / 100, p[3] / 100)) }
    end
    for _, p in ipairs(PORTALS) do
        if wanted(p) then
            out[#out + 1] = { name = ns.Name(p.names), both = p.both, from = Yards(p.from), to = Yards(p.to), data = p }
        end
    end
    return out
end

-- those you can take
function ns.Portals() return Portals(function(p) return Mine(p[1]) and OfRace(p) end) end

-- those on the map
local function PortalWanted(p) return Wanted("portal", p[1]) and (not p.race or ns.Opt("racePortal")) end

function P:OnCreate(pin)
    pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pin.border = pin:CreateTexture(nil, "OVERLAY")
    pin.border:SetAtlas("WhiteCircle-RaidBlips")
    pin.border:SetAllPoints()
    pin.border:SetAlpha(0)
end

-- an icon where one stops: { instance, yards north, yards west }; faction: whose it is; portal: its row of PORTALS
local function Stop(kind, faction, name, at, portal, oneWay)
    local pin = P:Acquire()
    pin.icon:SetTexture(portal and portal.icon or ICONS[kind])
    pin.route, pin.kind, pin.faction, pin.portal, pin.oneWay = name, kind, faction, portal, oneWay
    P:Place(pin, Geo.FromYards(at[1], at[2], at[3]))
end

function P:Refresh()
    self:ReleaseAll()
    ns.Sailings.Clear()
    for _, t in ipairs(ns.TRANSPORTS) do
        local kind, faction, docks = t[1], t[2], t[5]
        if Wanted(kind, faction) then
            for _, line in ipairs(ns.Sailings.Lines(t)) do
                ns.Sailings.Add(line)
            end
            for _, d in ipairs(docks) do Stop(kind, faction, ns.Name(t[6]), d) end
        end
    end
    if ns.TRAM and Wanted("tram", "A") then
        for i = 1, 2 do Stop("tram", "A", ns.Name(ns.TRAM.names), ns.TRAM[i]) end
    end
    for _, p in ipairs(Portals(PortalWanted)) do
        Stop("portal", p.data[1], p.name, p.from, p.data, not p.both)
        if p.both then Stop("portal", p.data[1], p.name, p.to, p.data) end
    end
end

function P:Tooltip(pin, tip)
    tip:SetText(pin.route, 1, 1, 1)
    tip:AddLine(pin.oneWay and L.PORTAL_ONE_WAY or L[KINDS[pin.kind]], 0.7, 0.7, 0.7)
    -- (the other faction's in orange: you can board it, but it is not meant for you; in red what you can never take)
    if Mine(pin.faction) then
        tip:AddLine(L["OPT_" .. SIDES[pin.faction]:upper()], 0.7, 0.7, 0.7)
    else
        tip:AddLine(L["OPT_" .. SIDES[pin.faction]:upper()], 1, 0.6, 0.2)
    end
    if pin.portal and pin.portal.race then
        local able = OfRace(pin.portal)
        tip:AddLine(L.ONLY_HIGH_ORDER, able and 0.7 or 1, able and 0.7 or 0.3, able and 0.7 or 0.25)
    end
    tip:AddLine(L.CTRL_NAVIGATE, 0.6, 0.6, 0.6)
end

function P:OnClick(pin, button)
    if button ~= "LeftButton" or not IsControlKeyDown() then return end
    local mapID, x, y = Geo.ZoneAt(pin.u, pin.v)
    if mapID then ns.Waypoints.Add(mapID, x, y, pin.route, { navigate = true, temp = true }) end
end

local IS_OURS = { racePortal = true }
for _, option in pairs(OPTIONS) do IS_OURS[option] = true end
for _, option in pairs(SIDES) do IS_OURS[option] = true end
ns.On("ZMAP_OPTION", function(key)
    if not IS_OURS[key] then return end
    P:Update()
    ns.Sailings.Update()
end)
