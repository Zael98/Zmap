-- You on the map: the arrow (turning as you turn), a ping when the map opens, your coordinates below.
local _, ns = ...
local L, Geo = ns.L, ns.Geo

local P = ns.Pins.New("player", { level = 90, size = 28 })
local pin

function P:OnCreate(p)
    p.icon:SetAtlas("minimaparrow")
    p.ring = ns.Pins.Ring(p, 28)
    p.ring:Hide()
end

function P:Tooltip(p, tip)
    tip:SetText(UnitName("player"), 1, 1, 1)
    if p.mapID then tip:AddLine(Geo.Where(p.mapID, p.x, p.y), 1, 0.82, 0) end
end

function P:OnClick(_, button)
    if button == "RightButton" then ns.Waypoints.LinkAt(pin.u, pin.v) end
end

-- the arrow where you are, turned as you are (and with the tram: turn), and the view with it, when it follows you
local function Follow(u, v, turn)
    P:Place(pin, u, v)
    local facing = Geo.Facing()
    if facing then pin.icon:SetRotation(facing + turn) end
    ns.Map.Follow(u, v)
end

local function Update()
    pin = pin or P:Acquire()
    local u, v, mapID, x, y = Geo.UnitPosition("player")
    local text, turn = u and L.PLAYER_AT:format(Geo.Name(mapID), ns.Coords(x, y)), 0
    if not u then   -- the Deeprun Tram has no map, but you are on its line, as far along it as you are
        u, v, turn = Geo.OnTram()
        text = u and ns.Name(ns.TRAM.names)
    end
    if not u then
        pin:Hide()
        ns.Map.SetPlayerText(L.NO_POSITION_SHORT)
        return
    end
    pin:Show()
    pin.mapID, pin.x, pin.y = mapID, x, y
    ns.Map.SetPlayerText(text)
    Follow(u, v, turn)
end

function P:Refresh() Update() end

ns.On("ZMAP_TICK", function() if P.frame and P.frame:IsShown() then Update() end end)

-- between the ticks, every frame: the arrow where you are and how you face (the world's yards: plain numbers, no
-- garbage), so it glides instead of jumping ten times a second
local glider = CreateFrame("Frame")
glider:SetScript("OnUpdate", function()
    if not (pin and pin:IsShown() and ns.Map.IsShown()) then return end
    local wx, wy, instance = Geo.PlayerYards()
    local u, v, turn = Geo.FromYards(instance, wx, wy)
    if not u then u, v, turn = Geo.FromTram(instance, wx, wy) end
    if u then Follow(u, v, turn or 0) end
end)

-- the ping: a ring that grows and fades for two seconds after the map opens
local animator = CreateFrame("Frame")
local pingUntil = 0
local function Animate()
    local left = pingUntil - GetTime()
    if not pin or left <= 0 or not ns.Map.IsShown() then
        if pin then pin.ring:Hide() end
        animator:SetScript("OnUpdate", nil)
        return
    end
    local p = 1 - left / 2
    pin.ring:Show()
    pin.ring:SetSize(28 + 90 * p, 28 + 90 * p)
    pin.ring:SetAlpha(1 - p)
end

ns.On("ZMAP_SHOW", function()
    pingUntil = GetTime() + 2
    animator:SetScript("OnUpdate", ns.Guard(Animate))
end)
