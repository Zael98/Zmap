-- Boats, zeppelins and airships you can take: the way each sails (from the client's tables, Data/Places.lua)
-- and an icon at each dock. Alliance boats, Horde zeppelins, the neutral boats and the airships to Zephras Isle,
-- by your faction. Also the Deeprun Tram's two doors and the portals that are there for good.
local _, ns = ...
local L, Geo = ns.L, ns.Geo

local P = ns.Pins.New("transports", { land = true, level = 35, size = 20, option = "transports", minZoom = 1.3 })
local lines = ns.Pins.Lines()

local COLORS = { boat = { 0.35, 0.68, 1 }, zeppelin = { 1, 0.5, 0.2 }, airship = { 0.75, 0.6, 1 } }
local ICONS = { boat = "Interface\\Icons\\INV_AllianceShipMount", zeppelin = "Interface\\Icons\\INV_HordeZeppelinMount",
    airship = "Interface\\Icons\\INV_AllianceShipMount", tram = "Interface\\Icons\\Trade_Engineering",
    portal = "Interface\\Icons\\Spell_Arcane_PortalDarnassus" }
local KINDS = { boat = "BOAT", zeppelin = "ZEPPELIN", airship = "AIRSHIP", tram = "TRAM", portal = "PORTAL" }

-- Portals that are always there (the client's tables have none: Dalaran's is where QuestieDB has it, the others where the
-- original game has them): { faction, from = { uiMapID, x, y } (percent), to = { ... }, both = it goes back too, races =
-- { [race ID] } (only theirs), names in the data's languages }
local PORTALS = {
    { "A", from = { 1438, 55.9, 89.7 }, to = { 1457, 30.4, 41.5 }, both = true,
        names = { "Rut'theran Village - Darnassus", "Aldea Rut'theran - Darnassus", "Aldea Rut'theran - Darnassus", "Rut'theran - Darnassus", "Rut'theran - Darnassus", "Vila de Rut'theran - Darnassus", nil, "Деревня Рут'теран - Дарнасс", "루테란 마을 - 다르나서스", "鲁瑟兰村 - 达纳苏斯", "魯瑟蘭村 - 達納蘇斯" } },
    -- the High Order Skyborne's, from Dalaran; there is none back
    { "A", from = { 1416, 12.04, 56.21 }, to = { 1453, 49.1, 87 }, races = { [95] = true },
        names = { "Dalaran - Stormwind City", "Dalaran - Ciudad de Ventormenta", "Dalaran - Ciudad de Ventormenta", "Dalaran - Stormwind", "Dalaran - Hurlevent", "Dalaran - Ventobravo", nil, "Даларан - Штормград", "달라란 - 스톰윈드", "达拉然 - 暴风城", "達拉然 - 暴風城" } },
}

local function Mine(faction)
    local f = UnitFactionGroup("player")
    return faction == "N" or (faction == "A" and f == "Alliance") or (faction == "H" and f == "Horde")
end

-- the portals you can take: { { name, both, from, to }, ... }, each end { instance, yards north, yards west }
function ns.Portals()
    local out = {}
    local function Yards(p)
        local instance = Geo.Instance(p[1])
        return { instance, Geo.ToYards(instance, Geo.ToWorld(p[1], p[2] / 100, p[3] / 100)) }
    end
    for _, p in ipairs(PORTALS) do
        if Mine(p[1]) and (not p.races or p.races[select(3, UnitRace("player"))]) then
            out[#out + 1] = { name = ns.Name(p.names), both = p.both, from = Yards(p.from), to = Yards(p.to) }
        end
    end
    return out
end

function P:OnCreate(pin)
    pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pin.border = pin:CreateTexture(nil, "OVERLAY")
    pin.border:SetAtlas("WhiteCircle-RaidBlips")
    pin.border:SetAllPoints()
    pin.border:SetAlpha(0)
end

-- an icon where one stops: { instance, yards north, yards west }
local function Stop(kind, name, at, oneWay)
    local pin = P:Acquire()
    pin.icon:SetTexture(ICONS[kind])
    pin.route, pin.kind, pin.oneWay = name, kind, oneWay
    P:Place(pin, Geo.FromYards(at[1], at[2], at[3]))
end

function P:Refresh()
    self:ReleaseAll()
    lines:Clear()
    for _, t in ipairs(ns.TRANSPORTS) do
        local kind, faction, name, pieces, docks = t[1], t[2], t[3], t[4], t[5]
        if Mine(faction) then
            local c = COLORS[kind]
            local prev
            for _, piece in ipairs(pieces) do
                local pts = {}
                for i = 1, #piece[2] - 1, 2 do
                    local u, v = Geo.FromYards(piece[1], piece[2][i], piece[2][i + 1])
                    pts[#pts + 1], pts[#pts + 2] = u, v
                end
                if prev then   -- open sea between the pieces (another continent, or a jump): faint
                    lines:Add(prev[1], prev[2], pts[1], pts[2], c[1], c[2], c[3], 0.25, 2)
                end
                lines:AddPath(pts, c[1], c[2], c[3], 0.6, 2)
                prev = { pts[#pts - 1], pts[#pts] }
            end
            for _, d in ipairs(docks) do Stop(kind, ns.Name(t[6]), d) end
        end
    end
    if ns.TRAM and Mine("A") then
        for i = 1, 2 do Stop("tram", ns.Name(ns.TRAM.names), ns.TRAM[i]) end
    end
    for _, p in ipairs(ns.Portals()) do
        Stop("portal", p.name, p.from, not p.both)
        if p.both then Stop("portal", p.name, p.to) end
    end
end

function P:Tooltip(pin, tip)
    tip:SetText(pin.route, 1, 1, 1)
    tip:AddLine(pin.oneWay and L.PORTAL_ONE_WAY or L[KINDS[pin.kind]], 0.7, 0.7, 0.7)
    tip:AddLine(L.CTRL_NAVIGATE, 0.6, 0.6, 0.6)
end

function P:OnClick(pin, button)
    if button ~= "LeftButton" or not IsControlKeyDown() then return end
    local mapID, x, y = Geo.ZoneAt(pin.u, pin.v)
    if mapID then ns.Waypoints.Add(mapID, x, y, pin.route, { navigate = true, temp = true }) end
end

function P:OnHidden() lines:Clear() end
