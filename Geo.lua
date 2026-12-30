-- Where things are. The stitched map is Azeroth's map (947): a point on it is (u, v), each 0..1, and the
-- canvas draws it W x H "world units" big. Every zone has its rectangle on it (Data/Maps.lua, from the
-- client's own tables), so a zone's coordinates, the world's yards and the canvas all convert here.
local _, ns = ...
local Geo = {}
ns.Geo = Geo

local W, H = 1002, 668   -- Azeroth's map art, in pixels: the canvas's size in world units
Geo.W, Geo.H = W, H

local MAPS, TRANSFORM, TRAM = ns.MAPS, ns.WORLD_TRANSFORM, ns.TRAM
local IsSecret = ns.IsSecret
local CONTINENTS = { 1415, 1414 }
local ADT = 533 + 1 / 3  -- the world's terrain tiles, in yards

local NONE = {}

function Geo.Info(mapID) return MAPS[mapID] end

function Geo.Kind(mapID)
    local d = MAPS[mapID]
    return d and d[1]
end

function Geo.Instance(mapID)
    local d = MAPS[mapID]
    return d and d[3]
end

-- its exploration overlays: { { width, height, x, y (pixels of its art), { its areas' IDs }, files... }, ... }
function Geo.Overlays(mapID)
    local d = MAPS[mapID]
    return d and d[7] or NONE
end

-- l, r, t, b: the map's rectangle on Azeroth's map
function Geo.Rect(mapID)
    local d = MAPS[mapID]
    if not d then return end
    local rect = d[4]
    return rect[1], rect[2], rect[3], rect[4]
end

-- the zone's name in the client's language
function Geo.Name(mapID)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    if info and info.name and info.name ~= "" then return info.name end
    local d = MAPS[mapID]
    return d and ns.Name(d[6]) or "?"
end

-- a place in words: "Elwynn Forest  42.0, 65.0"
function Geo.Where(mapID, x, y) return ("%s  %s"):format(Geo.Name(mapID), ns.Coords(x, y)) end

-- whether two places (a map, x, y) are the same one, but for what the game or a link rounds off
function Geo.Same(m1, x1, y1, m2, x2, y2)
    return m1 == m2 and math.abs(x1 - x2) < 0.0005 and math.abs(y1 - y2) < 0.0005
end

-- the zones and cities on the stitched map, in a fixed order
local stitched
function Geo.Zones()
    if not stitched then
        stitched = {}
        for id, d in pairs(MAPS) do
            if d[1] == "zone" or d[1] == "city" then stitched[#stitched + 1] = id end
        end
        table.sort(stitched)
    end
    return stitched
end

-- a zone's (x, y) -> (u, v)
function Geo.ToWorld(mapID, x, y)
    local l, r, t, b = Geo.Rect(mapID)
    if not l then return end
    return l + (r - l) * x, t + (b - t) * y
end

-- (u, v) -> that zone's (x, y)
function Geo.ToZone(mapID, u, v)
    local l, r, t, b = Geo.Rect(mapID)
    if not l then return end
    return (u - l) / (r - l), (v - t) / (b - t)
end

-- whether a map's rectangle reaches into a part of the stitched map (u0 to u1, v0 to v1)
function Geo.Meets(mapID, u0, v0, u1, v1)
    local l, r, t, b = Geo.Rect(mapID)
    return l ~= nil and l < u1 and r > u0 and t < v1 and b > v0
end

-- whether a point of a zone (x, y) is in the rectangle of one of its exploration overlays
function Geo.InOverlay(overlay, x, y)
    x, y = x * W - overlay[3], y * H - overlay[4]   -- (every zone's art has Azeroth's map's size)
    return x >= 0 and x <= overlay[1] and y >= 0 and y <= overlay[2]
end

-- world yards (UnitPosition's x north, y west) on a continent -> (u, v)
function Geo.FromYards(instance, wx, wy)
    local T = TRANSFORM[instance]
    if not T or not wx then return end
    return T[1] + T[2] * wy, T[3] + T[4] * wx
end

-- The Deeprun Tram is a world of its own with no map of it: its yards -> (u, v) on the line between its doors, as far
-- along it as they are, and how much the tram is turned from that line (to turn a facing with it)
function Geo.FromTram(instance, wx, wy)
    local inside = TRAM and TRAM.inside
    if not (wx and inside and instance == inside[1][1]) then return end
    local a, b, p, q = inside[1], inside[2], TRAM[1], TRAM[2]
    local dx, dy = b[2] - a[2], b[3] - a[3]
    local f = math.max(0, math.min(1, ((wx - a[2]) * dx + (wy - a[3]) * dy) / (dx * dx + dy * dy)))
    local u, v = Geo.FromYards(p[1], p[2] + (q[2] - p[2]) * f, p[3] + (q[3] - p[3]) * f)
    return u, v, math.atan2(q[3] - p[3], q[2] - p[2]) - math.atan2(dy, dx)   -- (a facing: from north, towards west)
end

-- (u, v) -> world yards on that continent
function Geo.ToYards(instance, u, v)
    local T = TRANSFORM[instance]
    if not T then return end
    return (v - T[3]) / T[4], (u - T[1]) / T[2]
end

-- yards between two points on the same continent
function Geo.Yards(instance, u1, v1, u2, v2)
    local T = TRANSFORM[instance]
    if not T then return end
    local dy, dx = (u2 - u1) / T[2], (v2 - v1) / T[4]
    return math.sqrt(dx * dx + dy * dy)
end

-- Two marks of the same thing closer than this (yards) are one place: an NPC the data has at several spots a few
-- yards apart (a patrol, the same spot seen twice), the anvils of one smithy, the mailbox it lists twice
Geo.PLACE = 40

-- Of some points ({ mapID, x, y, ... }), those not closer than `yards` to one kept before them on the same continent
-- (with `kind`, kind(point): only to one of the same kind). Points off the stitched map stay.
function Geo.Thin(points, yards, kind)
    local out, grid, r2 = {}, {}, yards * yards
    for _, p in ipairs(points) do
        local u, v = Geo.ToWorld(p[1], p[2], p[3])
        local inst = u and Geo.Instance(p[1])
        local wx, wy
        if inst then wx, wy = Geo.ToYards(inst, u, v) end
        local cells, cx, cy, near
        if wx then   -- (a grid of `yards` cells: only the 9 round a point can hold one that close)
            local key = tostring(kind and kind(p) or "") .. "|" .. inst
            cells = grid[key]
            if not cells then
                cells = {}
                grid[key] = cells
            end
            cx, cy = math.floor(wx / yards), math.floor(wy / yards)
            for gx = cx - 1, cx + 1 do
                for gy = cy - 1, cy + 1 do
                    for _, q in ipairs(cells[gx * 65536 + gy] or NONE) do
                        if (q[1] - wx) ^ 2 + (q[2] - wy) ^ 2 < r2 then near = true end
                    end
                end
            end
        end
        if not near then
            out[#out + 1] = p
            if cells then
                local cell = cells[cx * 65536 + cy]
                if not cell then
                    cell = {}
                    cells[cx * 65536 + cy] = cell
                end
                cell[#cell + 1] = { wx, wy }
            end
        end
    end
    return out
end

-- the size of a terrain tile on that continent, in (u, v), and the tile under a world point
function Geo.TileSize(instance)
    local T = TRANSFORM[instance]
    return -T[2] * ADT, -T[4] * ADT
end
Geo.ADT = ADT

local function Contains(mapID, u, v)
    local l, r, t, b = Geo.Rect(mapID)
    return l and u >= l and u <= r and v >= t and v <= b
end

-- a zone on an instance of its own (Zephras Isle), placed in a sea of Azeroth's map: the world is its parent
function Geo.IsIsle(mapID)
    local d = MAPS[mapID]
    return d ~= nil and d[1] == "zone" and d[2] == ns.WORLD
end

-- the continents and the isles: every map a position on the stitched map can be on
local lands
function Geo.Lands()
    if not lands then
        lands = { unpack(CONTINENTS) }
        for _, id in ipairs(Geo.Zones()) do
            if Geo.IsIsle(id) then lands[#lands + 1] = id end
        end
    end
    return lands
end

-- The zone under a point of the stitched map: mapID, x, y (its own coordinates). The client knows the
-- zones' true outlines; without it, the smallest zone whose rectangle holds the point.
function Geo.ZoneAt(u, v)
    if C_Map and C_Map.GetMapInfoAtPosition then
        for _, id in ipairs(Geo.Zones()) do
            if Geo.IsIsle(id) and Contains(id, u, v) then
                local x, y = Geo.ToZone(id, u, v)
                return id, x, y
            end
        end
        for _, cont in ipairs(CONTINENTS) do
            if Contains(cont, u, v) then
                local cu, cv = Geo.ToZone(cont, u, v)
                local info = C_Map.GetMapInfoAtPosition(cont, cu, cv)
                local id = info and info.mapID
                if id and id ~= cont and MAPS[id] then
                    local x, y = Geo.ToZone(id, u, v)
                    return id, x, y
                end
            end
        end
        return
    end
    return Geo.ZoneByRect(u, v)
end

-- the capital city whose rectangle holds a point (its map's id), or nil
function Geo.CityAt(u, v)
    for id, d in pairs(MAPS) do
        if d[1] == "city" and Contains(id, u, v) then return id end
    end
end

-- the smallest zone whose rectangle holds a point: mapID, x, y (what ZoneAt answers without the client)
function Geo.ZoneByRect(u, v)
    local best, area
    for _, id in ipairs(Geo.Zones()) do
        if MAPS[id][1] == "zone" and Contains(id, u, v) then
            local l, r, t, b = Geo.Rect(id)
            local a = (r - l) * (b - t)
            if not area or a < area then best, area = id, a end
        end
    end
    if best then
        local x, y = Geo.ToZone(best, u, v)
        return best, x, y
    end
end

-- The map a unit is on that the stitched map knows (a city's district or a cave climbs to its zone).
local function KnownMapFor(unit)
    local mapID = C_Map.GetBestMapForUnit(unit)
    for _ = 1, 6 do
        if not mapID or mapID == 0 then return end
        local kind = Geo.Kind(mapID)
        if kind == "zone" or kind == "city" then return mapID end
        if kind then return end   -- the continent or the world itself: no zone position
        local info = C_Map.GetMapInfo(mapID)
        mapID = info and info.parentMapID
    end
end

-- A unit's place: u, v, mapID, x, y; nothing in an instance or where the game hides it.
function Geo.UnitPosition(unit)
    local mapID = KnownMapFor(unit)
    if not mapID then return end
    local pos = C_Map.GetPlayerMapPosition(mapID, unit)
    if not pos then return end
    local x, y = pos.x, pos.y
    if IsSecret(x, y) or not x or (x == 0 and y == 0) then return end
    local u, v = Geo.ToWorld(mapID, x, y)
    return u, v, mapID, x, y
end

-- where you are: mapID, x, y (that zone's coordinates)
function Geo.Here()
    local _, _, mapID, x, y = Geo.UnitPosition("player")
    return mapID, x, y
end

-- The player in yards (for the arrow): x, y, instance
function Geo.PlayerYards()
    local x, y, _, instance = UnitPosition("player")
    if IsSecret(x, y) or not x then return end
    return x, y, instance
end

-- how you face: from north, towards west (nil: the game does not say)
function Geo.Facing()
    local facing = GetPlayerFacing()
    if not IsSecret(facing) then return facing end
end

-- On the Deeprun Tram: where you are on the line between its doors and its turn (Geo.FromTram); nothing elsewhere
function Geo.OnTram()
    local x, y, instance = Geo.PlayerYards()
    return Geo.FromTram(instance, x, y)
end
