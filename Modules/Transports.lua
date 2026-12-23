-- Boats, zeppelins and airships you can take: the way each sails (from the client's tables, Data/Places.lua)
-- and an icon at each dock. Alliance boats, Horde zeppelins, the neutral Booty Bay boat and the airships to
-- Zephras Isle, by your faction.
local _, ns = ...
local L, Geo = ns.L, ns.Geo

local P = ns.Pins.New("transports", { land = true, level = 35, size = 20, option = "transports", minZoom = 1.3 })

local ICONS = { boat = "Interface\\Icons\\INV_AllianceShipMount", zeppelin = "Interface\\Icons\\INV_HordeZeppelinMount",
    airship = "Interface\\Icons\\INV_AllianceShipMount" }
local KINDS = { boat = "BOAT", zeppelin = "ZEPPELIN", airship = "AIRSHIP" }

local function Mine(faction)
    local f = UnitFactionGroup("player")
    return faction == "N" or (faction == "A" and f == "Alliance") or (faction == "H" and f == "Horde")
end

function P:OnCreate(pin)
    pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pin.border = pin:CreateTexture(nil, "OVERLAY")
    pin.border:SetAtlas("WhiteCircle-RaidBlips")
    pin.border:SetAllPoints()
    pin.border:SetAlpha(0)
end

function P:Refresh()
    self:ReleaseAll()
    ns.Sailings.Clear()
    for _, t in ipairs(ns.TRANSPORTS) do
        local kind, faction, docks = t[1], t[2], t[5]
        if Mine(faction) then
            for _, line in ipairs(ns.Sailings.Lines(t)) do
                ns.Sailings.Add(line)
            end
            for _, d in ipairs(docks) do
                local u, v = Geo.FromYards(d[1], d[2], d[3])
                local pin = self:Acquire()
                pin.icon:SetTexture(ICONS[kind])
                pin.route, pin.kind = ns.Name(t[6]), kind
                self:Place(pin, u, v)
            end
        end
    end
end

function P:Tooltip(pin, tip)
    tip:SetText(pin.route, 1, 1, 1)
    tip:AddLine(L[KINDS[pin.kind]], 0.7, 0.7, 0.7)
end
