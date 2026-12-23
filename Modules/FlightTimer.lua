-- While you fly, a timer; and the flights you take are timed and remembered, so that how long one takes (Flights.lua)
-- gets right
local _, ns = ...
local L = ns.L
local F = ns.Flights
local HopTime, Graph, TaxiMapID = F.HopTime, F.Graph, F.TaxiMapID

local flight     -- { from, to, name, taken, start, eta, length }
local FlightTime -- (below: the game's route at the flight master)
local bar

local function Bar()
    if bar then return bar end
    bar = CreateFrame("StatusBar", "ZmapFlightBar", UIParent, "BackdropTemplate")
    bar:SetSize(240, 18)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -96)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0.25, 0.6, 1)
    bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    bar:SetBackdropColor(0, 0, 0, 0.6)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER")
    return bar
end

local function Record(f, seconds)
    if not (f.from and f.to) or seconds < 5 then return end
    local key = f.from .. "-" .. f.to
    local old = ns.db.flights[key]
    ns.db.flights[key] = old and (old + seconds) / 2 or seconds
    -- how fast flights really are: from the trips flown in one hop (the game's route, else Zmap's guess of it)
    local hops = f.hops or select(2, F.Route(f.from, f.to))
    if hops and #hops == 1 then
        local samples = ns.db.flightSamples or {}
        samples[#samples + 1] = hops[1][3] / seconds
        while #samples > 20 do table.remove(samples, 1) end
        ns.db.flightSamples = samples
        local sorted = { unpack(samples) }
        table.sort(sorted)
        ns.db.flightSpeed = sorted[math.ceil(#sorted / 2)]
    end
end

local watcher = CreateFrame("Frame")
local function Watch()
    local now = GetTime()
    if not flight then
        watcher:SetScript("OnUpdate", nil)
        return
    end
    if not flight.start then
        if UnitOnTaxi("player") then
            flight.start = now
            flight.eta = FlightTime(flight)
        elseif now - flight.taken > 10 then   -- never took off
            flight = nil
        end
        return
    end
    if not UnitOnTaxi("player") then
        Record(flight, now - flight.start)
        flight = nil
        if bar then bar:Hide() end
        return
    end
    if not ns.Opt("flightTimer") then
        if bar then bar:Hide() end
        return
    end
    local b = Bar()
    local spent = now - flight.start
    if flight.eta then
        b:SetMinMaxValues(0, flight.eta)
        b:SetValue(math.min(spent, flight.eta))
        b.text:SetText(L.FLIGHT_TIMER:format(flight.name or "?", ns.Duration(math.max(0, flight.eta - spent))))
    else
        b:SetMinMaxValues(0, 1)
        b:SetValue(1)
        b.text:SetText(L.FLIGHT_TIMER_UP:format(flight.name or "?", ns.Duration(spent)))
    end
    b:Show()
end

-- The route the game flies to a slot of the open flight map: its hops as the data's paths (nil when the client
-- does not say, or a hop is not in the data). The game does not always take the quickest way Zmap would work out
-- (F.Route): it has its own route between two flight masters, through the stops it chooses.
local function GameRoute(slot, idBySlot)
    if not (GetNumRoutes and TaxiGetNodeSlot) then return end
    local ok, count = pcall(GetNumRoutes, slot)
    if not ok or type(count) ~= "number" or count < 1 then return end
    local hops = {}
    for hop = 1, count do
        local a, b = idBySlot[TaxiGetNodeSlot(slot, hop, true)], idBySlot[TaxiGetNodeSlot(slot, hop, false)]
        local path
        for _, p in ipairs(a and Graph()[a] or {}) do if p[2] == b then path = p end end
        if not path then return end
        hops[#hops + 1] = path
    end
    return hops
end

-- how long a flight takes: a whole trip timed before, else the game's route hop by hop, else Zmap's quickest
function FlightTime(f)
    local timed = f.from and f.to and ns.db.flights[f.from .. "-" .. f.to]
    if timed then return timed end
    if f.hops then
        local seconds = 0
        for _, p in ipairs(f.hops) do seconds = seconds + HopTime(p) end
        return seconds
    end
    return f.from and f.to and (F.Route(f.from, f.to)) or nil
end
F.FlightTime = FlightTime

local function OnTake(slot)
    local mapID = TaxiMapID()
    local ok, list = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
    local from, to, name
    local idBySlot = {}
    if ok and list then
        for _, n in ipairs(list) do
            if n.state == Enum.FlightPathState.Current then from = n.nodeID end
            if n.slotIndex == slot then to, name = n.nodeID, n.name end
            if n.slotIndex then idBySlot[n.slotIndex] = n.nodeID end
        end
    end
    flight = { from = from, to = to, name = name or (to and F.Name(to)), taken = GetTime(), hops = GameRoute(slot, idBySlot) }
    watcher:SetScript("OnUpdate", ns.Guard(Watch))
end

if TakeTaxiNode then hooksecurefunc("TakeTaxiNode", OnTake) end
