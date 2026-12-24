-- Flight masters of your faction on the map, the ones you know bright. Point at one to see the route from
-- the flight master nearest to you (or the one you clicked, to plan from elsewhere) and about how long it
-- takes (as FlightTimer.lua has timed them).
local _, ns = ...
local L, Geo = ns.L, ns.Geo
local F = {}
ns.Flights = F

local NODES, PATHS = ns.TAXI_NODES, ns.TAXI_PATHS
local known            -- [nodeID] = true / false (discovered) from the client; nil if it does not say
local clientNames = {} -- [nodeID] = its name in the client's language
local origin           -- the node you chose to plan from
local graph            -- [from] = { paths }

local P = ns.Pins.New("flights", { land = true, level = 40, size = 20, option = "flights", minZoom = 1.3 })
local route = ns.Pins.Lines()

local function MyFaction()
    local f = UnitFactionGroup("player")
    return f == "Alliance" and "A" or f == "Horde" and "H" or "N"
end

-- Nighthaven's two flights are the druids' alone, each faction's its own: one way, to Rut'theran Village and to Thunder
-- Bluff. They are offered to every druid who asks: nothing to discover.
local DRUIDS = { [62] = true, [63] = true }
local function IsDruid() return select(2, UnitClass("player")) == "DRUID" end

local function Mine(id) return NODES[id][4] == "N" or NODES[id][4] == MyFaction() end

local function Usable(id)
    return NODES[id] ~= nil and Mine(id) and (not DRUIDS[id] or IsDruid())
end

-- on the map: your faction's and the neutral ones; the other's and the druids', each with its own option
local function Wanted(id)
    return (Mine(id) or ns.Opt("otherFlights")) and (not DRUIDS[id] or ns.Opt("druidFlights"))
end

-- Which flight masters you know: the client's word when it marks some undiscovered; Forever's client marks
-- none (a level 1 knew all of them), so then the ones seen on a flight master's map (each character's,
-- learned there); before any, none.
local function Known(id)
    if DRUIDS[id] then return IsDruid() end
    if known then return known[id] ~= false end
    local learned = ns.char and ns.char.flights
    return learned ~= nil and learned[id] == true
end

function F.Name(id)
    return clientNames[id] or (NODES[id] and ns.Name(NODES[id][5])) or "?"
end

local function Where(id)
    local n = NODES[id]
    return Geo.FromYards(n[1], n[2], n[3])
end

-- the client says which flight masters you know (for any map, not only at a flight master)
local function ScanKnown()
    if not (C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return end
    local found = {}
    local any = false   -- (any marked undiscovered: the client's word can be trusted)
    for _, mapID in ipairs({ 1415, 1414 }) do
        local ok, list = pcall(C_TaxiMap.GetTaxiNodesForMap, mapID)
        if ok and type(list) == "table" then
            for _, info in ipairs(list) do
                if info.isUndiscovered then any = true end
                found[info.nodeID] = not info.isUndiscovered
                if info.name and info.name ~= "" then clientNames[info.nodeID] = info.name end
            end
        end
    end
    if any then known = found end
end

--------------------------------------------------------------------------------------------------------------
-- Routes and times
--------------------------------------------------------------------------------------------------------------

local function Speed()
    return ns.db.flightSpeed or ns.FLIGHT_SPEED
end

local function HopTime(path)
    return ns.db.flights[path[1] .. "-" .. path[2]] or path[3] / Speed()
end
F.HopTime = HopTime

local function Graph()
    if not graph then
        graph = {}
        for _, p in ipairs(PATHS) do
            graph[p[1]] = graph[p[1]] or {}
            table.insert(graph[p[1]], p)
        end
    end
    return graph
end
F.Graph = Graph

-- the quickest way from one node to another through nodes you know: seconds, { paths }
function F.Route(from, to)
    local graph = Graph()
    local dist, prev, done = { [from] = 0 }, {}, {}
    while true do
        local best, bd
        for id, d in pairs(dist) do
            if not done[id] and (not bd or d < bd) then best, bd = id, d end
        end
        if not best then return end
        if best == to then break end
        done[best] = true
        for _, p in ipairs(graph[best] or {}) do
            local n = p[2]
            if Usable(n) and (n == to or Known(n)) then
                local d = bd + HopTime(p)
                if not dist[n] or d < dist[n] then
                    dist[n], prev[n] = d, p
                end
            end
        end
    end
    local hops, at = {}, to
    while at ~= from do
        local p = prev[at]
        table.insert(hops, 1, p)
        at = p[1]
    end
    -- a whole trip timed before beats the sum of its hops
    return ns.db.flights[from .. "-" .. to] or dist[to], hops
end

-- for the route planner: the flight masters you can use { [id] = { instance, x, y } }, and their hops
-- { { from, to, seconds } }
function F.Network()
    local nodes, hops = {}, {}
    for id, n in pairs(NODES) do
        if Usable(id) and Known(id) then nodes[id] = { n[1], n[2], n[3] } end
    end
    for _, p in ipairs(PATHS) do
        if nodes[p[1]] and nodes[p[2]] then hops[#hops + 1] = { p[1], p[2], HopTime(p) } end
    end
    return nodes, hops
end

-- the known flight master nearest to you on this continent
function F.Nearest()
    local px, py, instance = Geo.PlayerYards()
    if not px then return end
    local best, bd
    for id, n in pairs(NODES) do
        if n[1] == instance and Usable(id) and Known(id) and not DRUIDS[id] then
            local d = (n[2] - px) ^ 2 + (n[3] - py) ^ 2
            if not bd or d < bd then best, bd = id, d end
        end
    end
    return best
end

local function From() return origin or F.Nearest() end

--------------------------------------------------------------------------------------------------------------
-- On the map
--------------------------------------------------------------------------------------------------------------

function P:OnCreate(pin)
    pin.glow = pin:CreateTexture(nil, "BACKGROUND")
    pin.glow:SetAtlas("Waypoint-MapPin-Highlight")
    pin.glow:SetPoint("CENTER")
    pin.glow:SetSize(34, 34)
    pin.glow:Hide()
end

function P:Refresh()
    self:ReleaseAll()
    ScanKnown()
    for id, n in pairs(NODES) do
        if Wanted(id) then
            local u, v = Where(id)
            local pin = self:Acquire()
            pin.id = id
            if Known(id) or not Usable(id) then
                pin.icon:SetAtlas(n[4] == "A" and "TaxiNode_Alliance" or n[4] == "H" and "TaxiNode_Horde" or "TaxiNode_Neutral")
            else
                pin.icon:SetAtlas("TaxiNode_Undiscovered")
            end
            pin.glow:SetShown(id == origin)
            self:Place(pin, u, v, id == origin and 1.2 or 1)
        end
    end
end

function P:Tooltip(pin, tip)
    local id = pin.id
    tip:SetText(F.Name(id), 1, 1, 1)
    -- (in red: why you can not use it)
    if not Mine(id) then tip:AddLine(NODES[id][4] == "H" and L.ONLY_HORDE or L.ONLY_ALLIANCE, 1, 0.3, 0.25) end
    if DRUIDS[id] then
        local able = IsDruid()
        tip:AddLine(L.ONLY_DRUIDS, able and 0.7 or 1, able and 0.7 or 0.3, able and 0.7 or 0.25)
        for _, p in ipairs(Graph()[id] or {}) do
            tip:AddLine(("%s: ~%s"):format(L.WAY_FLY:format(F.Name(id), F.Name(p[2])), ns.Duration(HopTime(p))), 1, 0.82, 0, true)
        end
    end
    if DRUIDS[id] or not Usable(id) then
        tip:AddLine(L.CTRL_NAVIGATE, 0.6, 0.6, 0.6)
        return
    end
    if not Known(id) then tip:AddLine(L.FLIGHT_UNKNOWN, 1, 0.4, 0.4) end
    local from = From()
    if from and from ~= id then
        local secs, hops = F.Route(from, id)
        if secs then
            local stops = #hops > 1 and L.FLIGHT_STOPS:format(#hops - 1) or L.FLIGHT_DIRECT
            tip:AddLine(L.FLIGHT_FROM:format(F.Name(from), ns.Duration(secs), stops), 1, 0.82, 0, true)
            if ns.db.flights[from .. "-" .. id] then tip:AddLine(L.FLIGHT_MEASURED, 0.5, 0.9, 0.5) end
        elseif Known(id) then
            tip:AddLine(L.FLIGHT_NO_ROUTE:format(F.Name(from)), 1, 0.5, 0.3, true)
        end
    end
    tip:AddLine(origin == id and L.FLIGHT_HINT_ORIGIN or L.FLIGHT_HINT, 0.6, 0.6, 0.6, true)
end

function P:OnEnter(pin)
    route:Clear()
    local from, hops = From(), nil
    if DRUIDS[pin.id] then
        hops = Graph()[pin.id]   -- (where it goes: nothing flies there)
    elseif from and from ~= pin.id then
        hops = select(2, F.Route(from, pin.id))
    end
    if not hops then return end
    for _, p in ipairs(hops) do
        local n = NODES[p[1]]
        local pts, poly = {}, p[5]
        for i = 1, #poly - 1, 2 do
            local u, v = Geo.FromYards(n[1], poly[i], poly[i + 1])
            pts[#pts + 1], pts[#pts + 2] = u, v
        end
        route:AddPath(pts, 1, 0.82, 0.1, 0.9, 3)
    end
end

function P:OnLeave() route:Clear() end

function P:OnClick(pin, button)
    if button == "LeftButton" and IsControlKeyDown() then
        local u, v = Where(pin.id)
        local mapID, x, y = Geo.ZoneAt(u, v)
        if mapID then ns.Waypoints.Add(mapID, x, y, F.Name(pin.id), { navigate = true, temp = true }) end
    elseif button == "LeftButton" and Usable(pin.id) and not DRUIDS[pin.id] then
        origin = origin ~= pin.id and pin.id or nil
        P:Update()
    elseif button == "RightButton" then
        origin = nil
        P:Update()
    end
end

ns.On("TAXI_NODE_STATUS_CHANGED", function() P:Update() end)
ns.On("ZMAP_OPTION", function(key) if key == "otherFlights" or key == "druidFlights" then P:Update() end end)
ns.On("ZMAP_HIDE", function() route:Clear() end)

--------------------------------------------------------------------------------------------------------------
-- At a flight master
--------------------------------------------------------------------------------------------------------------

-- the map its flights are on: the open flight map's, else your continent's
local function TaxiMapID()
    if FlightMapFrame and FlightMapFrame:IsShown() and FlightMapFrame.GetMapID then return FlightMapFrame:GetMapID() end
    local mapID = C_Map.GetBestMapForUnit("player")
    for _ = 1, 6 do
        local info = mapID and C_Map.GetMapInfo(mapID)
        if not info or info.mapType == Enum.UIMapType.Continent then break end
        mapID = info.parentMapID
    end
    return mapID
end
F.TaxiMapID = TaxiMapID

-- the flight masters this character knows: every one on a flight master's map
local function LearnKnown()
    local ok, list = pcall(C_TaxiMap.GetAllTaxiNodes, TaxiMapID())
    if not (ok and type(list) == "table") or not ns.char then return end
    ns.char.flights = ns.char.flights or {}
    for _, n in ipairs(list) do
        if n.nodeID then ns.char.flights[n.nodeID] = true end
    end
    P:Update()
end

ns.On("TAXIMAP_OPENED", function()
    known = nil
    ScanKnown()
    ns.Safe(LearnKnown)
end)
