-- What you have explored: the overlays of each zone, and any point of the map. Art.lua draws the rest dimmed, hidden or
-- highlighted, and Pins.lua leaves out the icons there.
local _, ns = ...
local Geo, Art = ns.Geo, ns.Art

local ART_W, ART_H = 1002, 668

-- the overlays of a zone you have explored: { [first fileDataID] = true }, kept until the exploration changes; nil
-- only when the client cannot tell (every overlay counts as explored then). The game gives nothing for a zone you have
-- never been to: nothing explored there.
local exploredCache = {}
function Art.Explored(mapID)
    if not (C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures) then return end
    local set = exploredCache[mapID]
    if not set then
        set = {}
        for _, e in ipairs(C_MapExplorationInfo.GetExploredMapTextures(mapID) or {}) do
            if e.fileDataIDs and e.fileDataIDs[1] then set[e.fileDataIDs[1]] = true end
        end
        exploredCache[mapID] = set
    end
    return set
end

-- whether a point of the map (u, v) is in a part of its zone you have not discovered: anywhere in a zone where you
-- have explored nothing, else inside some overlay of the zone and in none you have explored (a zone without
-- overlays counts as discovered)
local exactCache = {}   -- [mapID] = { [spot] = true (explored) / false }
local position
local function ExploredHere(mapID, x, y)
    local ask = C_MapExplorationInfo.GetExploredAreaIDsAtPosition
    if not (ask and CreateVector2D) then return end
    local spots = exactCache[mapID]
    if not spots then
        spots = {}
        exactCache[mapID] = spots
    end
    local spot = math.floor(x * 400) * 1000 + math.floor(y * 400)
    local known = spots[spot]
    if known ~= nil then return known end
    position = position or CreateVector2D(0, 0)
    position:SetXY(x, y)
    local ok, ids = pcall(ask, mapID, position)
    if not ok then return end
    known = type(ids) == "table" and #ids > 0
    spots[spot] = known
    return known
end

-- what you know of a point of the map (u, v): "seen", "unseen", or nil where the game keeps no exploration (no zone
-- there, a zone without overlays, a spot no overlay covers)
local ExplorationIn

-- A capital city has no exploration of its own: in Forever its map hangs from the continent, and its exploration is
-- an area of its zone's map (Stormwind on Elwynn's). All of it counts as its middle does there: a city reaches past
-- its zone's rectangle (Orgrimmar sits on Durotar's top edge), so each point by rectangle landed elsewhere.
-- the zone a city's exploration is an area of: the one with an overlay over the city's middle (the smallest zone
-- round it is not always it: Ironforge's middle is also inside the Wetlands' rectangle); mapID, x, y of the middle
local cityZones = {}
local function CityZone(cityID)
    local found = cityZones[cityID]
    if found == nil then
        local l, r, t, b = Geo.Rect(cityID)
        local cu, cv = (l + r) / 2, (t + b) / 2
        local best, area = false, nil
        for _, id in ipairs(Geo.Zones()) do
            local d = ns.MAPS[id]
            local zl, zr, zt, zb = Geo.Rect(id)
            if d[1] == "zone" and d[7] and cu >= zl and cu <= zr and cv >= zt and cv <= zb then
                local px, py = (cu - zl) / (zr - zl) * ART_W, (cv - zt) / (zb - zt) * ART_H
                for _, o in ipairs(d[7]) do
                    if px >= o[3] and px <= o[3] + o[1] and py >= o[4] and py <= o[4] + o[2] then
                        local a = (zr - zl) * (zb - zt)
                        if not area or a < area then best, area = id, a end
                        break
                    end
                end
            end
        end
        if not best then best = Geo.ZoneByRect(cu, cv) or false end
        found = { best, cu, cv }
        cityZones[cityID] = found
    end
    if found[1] then
        local x, y = Geo.ToZone(found[1], found[2], found[3])
        return found[1], x, y
    end
end

function Art.CityExploration(cityID)
    local mapID, x, y = CityZone(cityID)
    if mapID then return ExplorationIn(mapID, x, y) end
end

function Art.Exploration(u, v)
    -- inside a capital's rectangle: the city, whatever the client names there (the city, its zone, or nothing on
    -- the edge of a zone: Orgrimmar sits on Durotar's top edge)
    local city = Geo.CityAt(u, v)
    if city then return Art.CityExploration(city) end
    local mapID, x, y = Geo.ZoneAt(u, v)
    if mapID and ns.MAPS[mapID] and ns.MAPS[mapID][1] == "city" then return Art.CityExploration(mapID) end
    local overlays = mapID and ns.MAPS[mapID] and ns.MAPS[mapID][7]
    -- the client names no zone on some parts of a zone (outside the outline it uses for clicks): by rectangle
    if not (overlays and #overlays > 0) then mapID, x, y = Geo.ZoneByRect(u, v) end
    if mapID then return ExplorationIn(mapID, x, y) end
end

-- the same, on a zone's own coordinates
function ExplorationIn(mapID, x, y)
    local overlays = ns.MAPS[mapID] and ns.MAPS[mapID][7]
    local explored = overlays and #overlays > 0 and Art.Explored(mapID)
    if not explored then return end
    if next(explored) == nil then return "unseen" end
    -- the game's own answer, exact to the area's shape: an overlay's rectangle is much bigger than its land, so an
    -- explored area's rectangle took in unexplored land round it (its terrain showed)
    local exact = ExploredHere(mapID, x, y)
    if exact then return "seen" end
    local ok = exact ~= nil
    local px, py, inside = x * ART_W, y * ART_H, false
    for _, o in ipairs(overlays) do
        if px >= o[3] and px <= o[3] + o[1] and py >= o[4] and py <= o[4] + o[2] then
            if explored[o[6]] and not ok then return "seen" end   -- (no exact answer: by the rectangle)
            inside = true
        end
    end
    return inside and "unseen" or nil
end

function Art.Undiscovered(u, v)
    return Art.Exploration(u, v) == "unseen"
end

-- the exploration may have changed: it is asked for again
function Art.ForgetExploration()
    wipe(exploredCache)
    wipe(exactCache)
end
