-- The stitched map art, all of it the game's own textures (loaded by file ID), on the canvas in world units.
-- Bottom to top, and the zoom (1 = Azeroth's map filling the window) where each comes in:
--   world      Azeroth's map; muted once the continents are in (~2), it stays under everything
--   continents each continent's map, frame faded off, as Blizzard's continent map; muted once the zones
--              are in (~3.5), so its big lettering does not show through the gaps
--   zones      every zone's own map: its base art twice, through a wide soft "halo" mask (its mountains and
--              coasts, under every zone's land) and a tight "core" mask (its land), then its exploration
--              overlays on top, through the core mask too (Media/Masks: tools/build_data.py cuts them from
--              the overlays; where two zones' rectangles share land, their cores cross-fade)
--   terrain    the minimap's tiles, the real ground from above, when zoomed in close
--   cities     each capital's own map, faded round, once it is big enough on screen to read
-- An isle (a zone on an instance of its own, Zephras Isle) is in no art underneath: its zone is drawn from the
-- world's zoom on.
-- Zones and cities are built the first time they come into view, and hidden out of it.
local _, ns = ...
local Geo = ns.Geo
local Art = {}
ns.Art = Art

local W, H = Geo.W, Geo.H
local ART_W, ART_H, TILE = 1002, 668, 256
local MASKS = ns.MEDIA .. "Masks\\"
local MAX_TILES = 90            -- minimap tiles at once (more means we are too far out for them anyway)
local DIM = { 0.78, 0.76, 0.72 } -- unexplored overlays, when dimmed (with some of their colour taken out)
local MARK = { 1, 0.5, 0.2 }     -- ... when highlighted: each area you have still to discover stands out in its shape
local DIM_DESAT = 0.35
local SEAM = 1 + 1 / 256         -- terrain tiles overlap by a hair, so no seam shows between them

local worldFrame, contFrame, zoneRoot, isleRoot, terrainRoot, cityRoot
local zones, cities = {}, {}
local terrain, terrainPool = {}, {}   -- [tile key] = texture in use; spare textures

local function Smooth(a, b, x)
    local t = math.max(0, math.min(1, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
end
Art.Smooth = Smooth

local function Layer(parent, level)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f:SetFrameLevel(level)
    return f
end

-- A map's art: 1002 x 668 pixels in 256 px tiles, row by row (files), over a rectangle (l, r, t, b on 947).
-- The last column and row are cut to the art's edge (their files run past it).
local function TilesAt(parent, l, r, t, b, files, layer, sublevel, mask)
    local sx, sy = (r - l) * W / ART_W, (b - t) * H / ART_H
    local ox, oy = l * W, t * H
    local list = {}
    for i, fileID in ipairs(files) do
        local row, col = math.floor((i - 1) / 4), (i - 1) % 4
        local x0, y0 = col * TILE, row * TILE
        local w, h = math.min(TILE, ART_W - x0), math.min(TILE, ART_H - y0)
        if w > 0 and h > 0 then
            local tex = parent:CreateTexture(nil, layer, nil, sublevel)
            tex:SetTexture(fileID, nil, nil, "TRILINEAR")
            tex:SetTexCoord(0, w / TILE, 0, h / TILE)
            tex:SetSize(w * sx, h * sy)
            tex:SetPoint("TOPLEFT", parent, "TOPLEFT", ox + x0 * sx, -(oy + y0 * sy))
            if tex.SetSnapToPixelGrid then
                tex:SetSnapToPixelGrid(false)
                tex:SetTexelSnappingBias(0)
            end
            if mask then tex:AddMaskTexture(mask) end
            list[#list + 1] = tex
        end
    end
    return list
end

-- a map's own art over its rectangle
local function Tiles(parent, mapID, layer, sublevel, mask)
    local l, r, t, b = Geo.Rect(mapID)
    return TilesAt(parent, l, r, t, b, ns.MAPS[mapID][5], layer, sublevel, mask)
end

-- A mask stretched over a rectangle (Media/Masks/<file>).
local function MaskAt(parent, l, r, t, b, file)
    local mask = parent:CreateMaskTexture()
    mask:SetTexture(MASKS .. file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize((r - l) * W, (b - t) * H)
    mask:SetPoint("TOPLEFT", parent, "TOPLEFT", l * W, -t * H)
    return mask
end

local function Mask(parent, mapID, file)
    local l, r, t, b = Geo.Rect(mapID)
    return MaskAt(parent, l, r, t, b, file)
end

-- The power of two a texture file is padded to (the exploration overlays' last tiles: 16 px at least).
local function FileSize(px)
    local s = 16
    while s < px do s = s * 2 end
    return s
end

-- A zone's exploration overlays, tiled as Blizzard's map tiles them; through the zone's core mask too, so
-- they fade at its frame and cross-fade with a neighbour's where both paint the same strip of land.
local function Overlays(parent, mapID, mask)
    local l, r, t, b = Geo.Rect(mapID)
    local sx, sy = (r - l) * W / ART_W, (b - t) * H / ART_H
    local ox, oy = l * W, t * H
    local out = {}
    for _, o in ipairs(ns.MAPS[mapID][7] or {}) do
        local ow, oh, x, y = o[1], o[2], o[3], o[4]
        local cols, rows = math.ceil(ow / TILE), math.ceil(oh / TILE)
        local entry = { first = o[6], areas = o[5], tex = {}, x = x, y = y, w = ow, h = oh }
        for j = 1, rows do
            local ph = j < rows and TILE or (oh - TILE * (rows - 1))
            local fh = j < rows and TILE or FileSize(ph)
            for k = 1, cols do
                local pw = k < cols and TILE or (ow - TILE * (cols - 1))
                local fw = k < cols and TILE or FileSize(pw)
                local fileID = o[5 + (j - 1) * cols + k]
                if fileID then
                    local tex = parent:CreateTexture(nil, "ARTWORK", nil, 1)
                    tex:SetTexture(fileID, nil, nil, "TRILINEAR")
                    tex:SetTexCoord(0, pw / fw, 0, ph / fh)
                    tex:SetSize(pw * sx, ph * sy)
                    tex:SetPoint("TOPLEFT", parent, "TOPLEFT", ox + (x + TILE * (k - 1)) * sx, -(oy + (y + TILE * (j - 1)) * sy))
                    if mask then tex:AddMaskTexture(mask) end
                    entry.tex[#entry.tex + 1] = tex
                end
            end
        end
        out[#out + 1] = entry
    end
    return out
end

-- the zone's tint towards the zones' common colour (Data/Maps.lua's TINTS), with the option on
local WHITE = { 1, 1, 1 }
function Art.Tint(mapID)
    return ns.Opt("harmonize") and ns.TINTS and ns.TINTS[mapID] or WHITE
end

--------------------------------------------------------------------------------------------------------------
-- Exploration: overlays you have explored are drawn as they are; the rest shown, dimmed or hidden
--------------------------------------------------------------------------------------------------------------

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

local function CityExploration(cityID)
    local mapID, x, y = CityZone(cityID)
    if mapID then return ExplorationIn(mapID, x, y) end
end

function Art.Exploration(u, v)
    -- inside a capital's rectangle: the city, whatever the client names there (the city, its zone, or nothing on
    -- the edge of a zone: Orgrimmar sits on Durotar's top edge)
    local city = Geo.CityAt(u, v)
    if city then return CityExploration(city) end
    local mapID, x, y = Geo.ZoneAt(u, v)
    if mapID and ns.MAPS[mapID] and ns.MAPS[mapID][1] == "city" then return CityExploration(mapID) end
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

-- a texture of a part you have not discovered, as "Unexplored areas" says: shown as it is, dimmed, hidden or
-- highlighted
local function Unexplored(tex, undiscovered)
    local mode = ns.Opt("unexplored")
    if undiscovered and mode == "mark" then
        tex:SetVertexColor(MARK[1], MARK[2], MARK[3])
        if tex.SetDesaturation then tex:SetDesaturation(0) end
        tex:Show()
    elseif not undiscovered or mode == "show" then
        tex:SetVertexColor(1, 1, 1)
        if tex.SetDesaturation then tex:SetDesaturation(0) end
        tex:Show()
    elseif mode == "dim" then
        tex:SetVertexColor(DIM[1], DIM[2], DIM[3])
        if tex.SetDesaturation then tex:SetDesaturation(DIM_DESAT) end
        tex:Show()
    else
        tex:Hide()
    end
end

function Art.ApplyExplored(mapID)
    local z = zones[mapID]
    if not z then return end
    local explored = Art.Explored(mapID)
    local mode = ns.Opt("unexplored")
    local t = Art.Tint(mapID)
    local none = explored ~= nil and next(explored) == nil and #z.overlays > 0
    for _, tex in ipairs(z.base) do
        if not none or mode == "show" or mode == "mark" then
            tex:SetVertexColor(t[1], t[2], t[3])
            if tex.SetDesaturation then tex:SetDesaturation(0) end
            tex:Show()
        elseif mode == "dim" then
            tex:SetVertexColor(DIM[1] * t[1], DIM[2] * t[2], DIM[3] * t[3])
            if tex.SetDesaturation then tex:SetDesaturation(DIM_DESAT) end
            tex:Show()
        else
            tex:Hide()
        end
    end
    for _, o in ipairs(z.overlays) do
        local seen = not explored or explored[o.first] == true
        o.explored = seen
        for _, tex in ipairs(o.tex) do
            if not seen and mode == "mark" then
                tex:SetVertexColor(MARK[1] * t[1], MARK[2] * t[2], MARK[3] * t[3])
                if tex.SetDesaturation then tex:SetDesaturation(0) end
                tex:SetDrawLayer("ARTWORK", 0)
                tex:Show()
            elseif seen or mode == "show" then
                tex:SetVertexColor(t[1], t[2], t[3])
                if tex.SetDesaturation then tex:SetDesaturation(0) end
                tex:SetDrawLayer("ARTWORK", seen and 1 or 0)
                tex:Show()
            elseif mode == "dim" then
                tex:SetVertexColor(DIM[1] * t[1], DIM[2] * t[2], DIM[3] * t[3])
                if tex.SetDesaturation then tex:SetDesaturation(DIM_DESAT) end
                tex:SetDrawLayer("ARTWORK", 0)
                tex:Show()
            else
                tex:Hide()
            end
        end
    end
end

--------------------------------------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------------------------------------

local function BuildZone(mapID)
    local root = Geo.IsIsle(mapID) and isleRoot or zoneRoot
    local base = root:GetFrameLevel()
    local z = {}
    z.halo = Layer(root, base + 1)
    z.core = Layer(root, base + 2)
    z.over = Layer(root, base + 3)
    z.base = Tiles(z.halo, mapID, "BORDER", 0, Mask(z.halo, mapID, mapID .. "h"))
    for _, tex in ipairs(Tiles(z.core, mapID, "BORDER", 0, Mask(z.core, mapID, mapID .. "c"))) do z.base[#z.base + 1] = tex end
    z.overlays = Overlays(z.over, mapID, Mask(z.over, mapID, mapID .. "c"))
    zones[mapID] = z
    Art.ApplyExplored(mapID)
    return z
end

-- a city's own map: dimmed or hidden while you have not discovered its place on its zone's map
-- a terrain tile where you have not been follows "Unexplored areas" like the map: dimmed, or not shown with "hide
-- them"; it counts as discovered if any of its points (middle, corners) is
local function ApplyTerrainTile(tex)
    local unseen = false
    for _, p in ipairs(tex.points) do
        local state = Art.Exploration(p[1], p[2])
        if state == "seen" then unseen = false break end
        if state == "unseen" then unseen = true end
    end
    Unexplored(tex, unseen)
end

local function ApplyCity(mapID)
    local f = cities[mapID]
    if not f then return end
    local undiscovered = CityExploration(mapID) == "unseen"
    for _, tex in ipairs(f.tiles) do Unexplored(tex, undiscovered) end
end

local function BuildCity(mapID)
    local f = Layer(cityRoot, cityRoot:GetFrameLevel() + 1)
    f.tiles = Tiles(f, mapID, "ARTWORK", 0, Mask(f, mapID, "city"))
    cities[mapID] = f
    ApplyCity(mapID)
    return f
end

--------------------------------------------------------------------------------------------------------------
-- Caves (Data/Caves.lua: Blizzard's micro maps) at their place, their whole picture without its frame (a
-- mask cut to the cave's shape left parts of it out): zoom right in on one and it surfaces, the land above
-- it dimmed; zoom back out and it sinks
--------------------------------------------------------------------------------------------------------------

local CAVE_FULL, CAVE_START = 2.2, 3.5     -- the view's width / the cave's where it has surfaced / starts to
local caveRoot, caveDim
local caves = {}   -- [id] = its frame
local floorOf = {} -- [a cave's first floor] = the floor shown (another one, chosen)
local focused      -- the cave looked at (its first floor), for its floors' buttons

-- a cave's rectangle on 947: l, r, t, b (its picture's top left is the box's north-west: max X, max Y)
function Art.CaveRect(id)
    local c = ns.CAVES and ns.CAVES[id]
    if not c then return end
    local u0, v0 = Geo.FromYards(c[2], c[5], c[6])
    local u1, v1 = Geo.FromYards(c[2], c[3], c[4])
    if not (u0 and u1) then return end
    return math.min(u0, u1), math.max(u0, u1), math.min(v0, v1), math.max(v0, v1)
end

-- a cave's floors (its first one's ID): { IDs in floor order }, one for a single floor
local floorLists = {}
function Art.CaveFloors(first)
    local list = floorLists[first]
    if list then return list end
    list = {}
    for id, c in pairs(ns.CAVES or {}) do
        if c[8] == first then list[#list + 1] = id end
    end
    table.sort(list, function(a, b) return ns.CAVES[a][9] < ns.CAVES[b][9] end)
    floorLists[first] = list
    return list
end

-- the floor shown of a cave (its first floor's ID), and choosing another
function Art.CaveFloor(first) return floorOf[first] or first end
function Art.SetCaveFloor(first, id)
    floorOf[first] = id
    Art.Update()
end
function Art.FocusedCave() return focused end

-- the cave a map point (u, v) lies in (its first floor), and its rectangle
function Art.CaveAt(u, v)
    for id, c in pairs(ns.CAVES or {}) do
        if c[8] == id then
            local l, r, t, b = Art.CaveRect(Art.CaveFloor(id))
            if l and u >= l and u <= r and v >= t and v <= b then return id, l, r, t, b end
        end
    end
end

local function BuildCave(id)
    local l, r, t, b = Art.CaveRect(id)
    local f = Layer(caveRoot, caveRoot:GetFrameLevel() + 1)
    TilesAt(f, l, r, t, b, ns.CAVES[id][7], "ARTWORK", 0, MaskAt(f, l, r, t, b, "frame"))
    caves[id] = f
    return f
end

-- each cave in view (the floor chosen of it) as far as it has surfaced; the land dimmed for the one you
-- look at
local function UpdateCaves(vl, vt, vr, vb, left, top, right, bottom)
    local on = ns.Opt("caves")
    local vw, vh = vr - vl, vb - vt
    local cx, cy = (vl + vr) / 2, (vt + vb) / 2
    local focus, best = 0, 0
    focused = nil
    for id, c in pairs(ns.CAVES or {}) do
        local l, r, t, b = Art.CaveRect(id)
        local a = 0
        if on and l and Art.CaveFloor(c[8]) == id and l * W < right and r * W > left and t * H < bottom and b * H > top then
            a = 1 - Smooth(CAVE_FULL, CAVE_START, vw / ((r - l) * W))
        end
        local f = caves[id]
        if a > 0.01 and not f then f = BuildCave(id) end
        if f then
            f:SetAlpha(a)
            f:SetShown(a > 0.01)
        end
        if a > 0.01 then
            local off = math.max(math.abs((l + r) / 2 * W - cx) / (vw / 2), math.abs((t + b) / 2 * H - cy) / (vh / 2))
            local here = a * (1 - Smooth(0.35, 0.8, off))
            focus = math.max(focus, here)
            if here > 0.5 and here > best then best, focused = here, c[8] end
        end
    end
    ns.Fire("ZMAP_CAVE", focused)
    caveDim:SetSize(vw * 3, vh * 3)
    caveDim:ClearAllPoints()
    caveDim:SetPoint("CENTER", caveRoot, "TOPLEFT", cx, -cy)
    caveDim:SetAlpha(0.45 * focus)
    caveDim:SetShown(focus > 0.01)
end

function Art.Init(canvas)
    local base = canvas:GetFrameLevel()
    worldFrame = Layer(canvas, base + 1)
    contFrame = Layer(canvas, base + 2)
    zoneRoot = Layer(canvas, base + 3)          -- its zones' halos, cores and overlays: + 1, + 2, + 3
    isleRoot = Layer(canvas, base + 3)          -- the isles' (as the zones', never faded)
    terrainRoot = Layer(canvas, base + 8)
    cityRoot = Layer(canvas, base + 9)          -- its cities: + 1
    caveRoot = Layer(canvas, base + 10)         -- the land dimmed under the caves; the caves: + 1
    caveDim = caveRoot:CreateTexture(nil, "BACKGROUND")
    caveDim:SetColorTexture(0.05, 0.035, 0.02, 1)
    Tiles(worldFrame, ns.WORLD, "BACKGROUND", 0)
    for id, d in pairs(ns.MAPS) do
        if d[1] == "continent" then
            Tiles(contFrame, id, "BACKGROUND", 0, Mask(contFrame, id, "frame"))
        end
    end
    Art.levelTop = base + 12                    -- above the art: lines and pins
end

--------------------------------------------------------------------------------------------------------------
-- Following the view
--------------------------------------------------------------------------------------------------------------

local function Overlaps(mapID, left, top, right, bottom)
    local l, r, t, b = Geo.Rect(mapID)
    return l * W < right and r * W > left and t * H < bottom and b * H > top
end

local wanted = {}   -- [instance * 4096 + tile] = its file: the tiles in view (kept between updates: no garbage)
local function UpdateTerrain(left, top, right, bottom, alpha)
    wipe(wanted)
    if alpha > 0.01 then
        local count = 0
        for instance in pairs(ns.WORLD_TRANSFORM) do
            local tiles = ns.MINIMAP[instance]
            if tiles then
                local wxa, wya = Geo.ToYards(instance, left / W, top / H)
                local wxb, wyb = Geo.ToYards(instance, right / W, bottom / H)
                local adt = Geo.ADT
                local tx0 = math.max(0, math.floor(32 - math.max(wya, wyb) / adt))
                local tx1 = math.min(63, math.floor(32 - math.min(wya, wyb) / adt))
                local ty0 = math.max(0, math.floor(32 - math.max(wxa, wxb) / adt))
                local ty1 = math.min(63, math.floor(32 - math.min(wxa, wxb) / adt))
                if (tx1 - tx0 + 1) * (ty1 - ty0 + 1) <= MAX_TILES then
                    for ty = ty0, ty1 do
                        for tx = tx0, tx1 do
                            local fileID = tiles[ty * 64 + tx]
                            if fileID and count < MAX_TILES then
                                count = count + 1
                                wanted[instance * 4096 + ty * 64 + tx] = fileID
                            end
                        end
                    end
                end
            end
        end
    end
    for key, tex in pairs(terrain) do
        if not wanted[key] then
            tex:Hide()
            terrain[key] = nil
            terrainPool[#terrainPool + 1] = tex
        end
    end
    for key, fileID in pairs(wanted) do
        if not terrain[key] then
            local instance, tile = math.floor(key / 4096), key % 4096
            local ty, tx = math.floor(tile / 64), tile % 64
            local u, v = Geo.FromYards(instance, (32 - ty) * Geo.ADT, (32 - tx) * Geo.ADT)
            local du, dv = Geo.TileSize(instance)
            local tex = table.remove(terrainPool) or terrainRoot:CreateTexture(nil, "ARTWORK")
            tex:SetTexture(fileID, nil, nil, "TRILINEAR")
            tex:SetSize(du * W * SEAM, dv * H * SEAM)
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", terrainRoot, "TOPLEFT", u * W, -v * H)
            tex.points = { { u + du / 2, v + dv / 2 }, { u, v }, { u + du, v }, { u, v + dv }, { u + du, v + dv } }
            ApplyTerrainTile(tex)
            terrain[key] = tex
        end
    end
    terrainRoot:SetAlpha(alpha)
    terrainRoot:SetShown(alpha > 0.01)
end

-- for /zmap diag: zones and cities built, terrain tiles in use
function Art.Stats()
    local z, c, t = 0, 0, 0
    for _ in pairs(zones) do z = z + 1 end
    for _ in pairs(cities) do c = c + 1 end
    for _ in pairs(terrain) do t = t + 1 end
    return z, c, t
end

function Art.Update()
    if not worldFrame then return end
    local left, top, right, bottom = ns.Map.ViewRect()
    local vl, vt, vr, vb = left, top, right, bottom
    local z, k = ns.Map.Zoom(), ns.Map.K()
    -- a margin around the view, so panning finds the next zone already there
    local mx, my = (right - left) * 0.25, (bottom - top) * 0.25
    left, top, right, bottom = left - mx, top - my, right + mx, bottom + my

    -- the world's map until the continents' are in; the continent's as Blizzard's continent map until the
    -- zones come in, then muted (its lettering would show through the gaps)
    local worldA = 1 - 0.65 * Smooth(1.5, 2.3, z)   -- (it stays under everything, muted: nowhere is left empty)
    local contA = Smooth(1.1, 1.6, z) * (1 - 0.75 * Smooth(2.8, 3.8, z))
    local zoneA = Smooth(2.6, 3.6, z)
    worldFrame:SetAlpha(worldA)
    contFrame:SetAlpha(contA)
    contFrame:SetShown(contA > 0.01)
    zoneRoot:SetAlpha(zoneA)
    zoneRoot:SetShown(zoneA > 0.01)
    for id, d in pairs(ns.MAPS) do
        if d[1] == "zone" and (zoneA > 0.01 or Geo.IsIsle(id)) then
            local seen = Overlaps(id, left, top, right, bottom)
            local zz = zones[id]
            if seen and not zz then zz = BuildZone(id) end
            if zz then
                zz.halo:SetShown(seen)
                zz.core:SetShown(seen)
                zz.over:SetShown(seen)
            end
        end
    end
    -- cities: once their own map is a few hundred pixels across on screen
    for id, d in pairs(ns.MAPS) do
        if d[1] == "city" then
            local l, r = Geo.Rect(id)
            local a = Smooth(260, 480, (r - l) * W * k) * zoneA
            local seen = a > 0.01 and Overlaps(id, left, top, right, bottom)
            local f = cities[id]
            if seen and not f then f = BuildCity(id) end
            if f then
                f:SetAlpha(a)
                f:SetShown(seen)
            end
        end
    end
    local terrainA = ns.Opt("minimap") and Smooth(11, 18, z) or 0
    UpdateTerrain(left, top, right, bottom, terrainA)
    UpdateCaves(vl, vt, vr, vb, left, top, right, bottom)
end

-- the zoom at which the minimap's terrain is fully in (for the options' text)
Art.TERRAIN_ZOOM = 18

ns.On("ZMAP_VIEW", Art.Update)

-- the zones, cities and terrain as the exploration and the option stand now
local function ApplyAll()
    for id in pairs(zones) do Art.ApplyExplored(id) end
    for id in pairs(cities) do ApplyCity(id) end
    for _, tex in pairs(terrain) do ApplyTerrainTile(tex) end
end

ns.On("MAP_EXPLORATION_UPDATED", function()
    wipe(exploredCache)
    wipe(exactCache)
    ApplyAll()
    if ns.Opt("hideUnexploredIcons") then ns.Pins.UpdateAll() end
end)

ns.On("ZMAP_OPTION", function(key)
    if key == "unexplored" or key == "harmonize" then
        ApplyAll()
    elseif key == "hideUnexploredIcons" then
        ns.Pins.UpdateAll()
    elseif (key == "minimap" or key == "caves") and ns.Map.IsShown() then
        Art.Update()
    end
end)

ns.On("ZMAP_SHOW", function()
    -- exploration may have changed while the map was closed
    wipe(exploredCache)
    wipe(exactCache)
    ApplyAll()
end)
