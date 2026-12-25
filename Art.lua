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
-- The caves are in CaveArt.lua, and what you have explored in Exploration.lua: both in ns.Art too.
local _, ns = ...
local Geo = ns.Geo
local Art = {}
ns.Art = Art

local W, H = Geo.W, Geo.H       -- (every map's own art has these many pixels too)
local TILE = 256
local MASKS = ns.MEDIA .. "Masks\\"
local MAX_TILES = 90            -- minimap tiles at once (more means we are too far out for them anyway)
local WHITE = { 1, 1, 1 }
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
Art.Layer = Layer

-- How Blizzard cuts a picture (w x h pixels) into files: in 256 px tiles, row by row. { { x, y, width, height, and the
-- part of its file it shows: left, right, top, bottom }, ... }. A map's last column and row are cut to the art's edge
-- (their files run past it); an exploration overlay's have files of their own size, a power of two (16 px at least).
local function FileSize(px)
    local s = 16
    while s < px do s = s * 2 end
    return s
end
function Art.Cut(w, h, isOverlay)
    local pieces = {}
    for y = 0, h - 1, TILE do
        for x = 0, w - 1, TILE do
            local pw, ph = math.min(TILE, w - x), math.min(TILE, h - y)
            local fw, fh = isOverlay and FileSize(pw) or TILE, isOverlay and FileSize(ph) or TILE
            pieces[#pieces + 1] = { x, y, pw, ph, 0, pw / fw, 0, ph / fh }
        end
    end
    return pieces
end

-- One of those pieces, of a picture whose top left corner is at (x, y) on the canvas, each pixel sx by sy of its units.
local function Piece(parent, fileID, p, x, y, sx, sy, layer, sublevel, mask)
    local tex = parent:CreateTexture(nil, layer, nil, sublevel)
    tex:SetTexture(fileID, nil, nil, "TRILINEAR")
    tex:SetTexCoord(p[5], p[6], p[7], p[8])
    tex:SetSize(p[3] * sx, p[4] * sy)
    tex:SetPoint("TOPLEFT", parent, "TOPLEFT", x + p[1] * sx, -(y + p[2] * sy))
    if mask then tex:AddMaskTexture(mask) end
    return tex
end

-- A map's art (its files) over a rectangle (l, r, t, b on 947).
local function TilesAt(parent, l, r, t, b, files, layer, sublevel, mask)
    local list = {}
    for i, p in ipairs(Art.Cut(W, H)) do
        local tex = files[i] and Piece(parent, files[i], p, l * W, t * H, r - l, b - t, layer, sublevel, mask)
        if tex then
            tex:SetSnapToPixelGrid(false)
            tex:SetTexelSnappingBias(0)
            list[#list + 1] = tex
        end
    end
    return list
end
Art.TilesAt = TilesAt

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
Art.MaskAt = MaskAt

local function Mask(parent, mapID, file)
    local l, r, t, b = Geo.Rect(mapID)
    return MaskAt(parent, l, r, t, b, file)
end

-- A zone's exploration overlays, tiled as Blizzard's map tiles them; through the zone's core mask too, so
-- they fade at its frame and cross-fade with a neighbour's where both paint the same strip of land.
-- { { first = its first file (what the game knows it by), tex = its textures }, ... }
local function Overlays(parent, mapID, mask)
    local l, r, t, b = Geo.Rect(mapID)
    local sx, sy = r - l, b - t
    local out = {}
    for _, o in ipairs(Geo.Overlays(mapID)) do
        local entry = { first = o[6], tex = {} }
        for i, p in ipairs(Art.Cut(o[1], o[2], true)) do
            local fileID = o[5 + i]
            if fileID then
                table.insert(entry.tex, Piece(parent, fileID, p, l * W + o[3] * sx, t * H + o[4] * sy, sx, sy, "ARTWORK", 1, mask))
            end
        end
        out[#out + 1] = entry
    end
    return out
end

-- the zone's tint towards the zones' common colour (Data/Maps.lua's TINTS), with the option on
function Art.Tint(mapID)
    return ns.Opt("harmonize") and ns.TINTS and ns.TINTS[mapID] or WHITE
end

--------------------------------------------------------------------------------------------------------------
-- Exploration: overlays you have explored are drawn as they are; the rest shown, dimmed or hidden
--------------------------------------------------------------------------------------------------------------

-- a texture in its zone's tint; one of a part you have not discovered as "Unexplored areas" says: shown as it is,
-- dimmed, hidden or highlighted
local function Paint(tex, undiscovered, tint)
    local mode = undiscovered and ns.Opt("unexplored") or "show"
    local c, t = mode == "mark" and MARK or mode == "dim" and DIM or WHITE, tint or WHITE
    tex:SetVertexColor(c[1] * t[1], c[2] * t[2], c[3] * t[3])
    tex:SetDesaturation(mode == "dim" and DIM_DESAT or 0)
    tex:SetShown(mode ~= "hide")
end

local function ApplyZone(mapID)
    local z = zones[mapID]
    local explored, tint = Art.Explored(mapID), Art.Tint(mapID)
    -- (nothing explored: the zone's base too, which is not highlighted)
    local none = explored ~= nil and next(explored) == nil and #z.overlays > 0 and ns.Opt("unexplored") ~= "mark"
    for _, tex in ipairs(z.base) do Paint(tex, none, tint) end
    for _, o in ipairs(z.overlays) do
        local seen = not explored or explored[o.first] == true
        for _, tex in ipairs(o.tex) do
            Paint(tex, not seen, tint)
            tex:SetDrawLayer("ARTWORK", seen and 1 or 0)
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
    ApplyZone(mapID)
    return z
end

-- a terrain tile where you have not been follows "Unexplored areas" like the map: dimmed, or not shown with "hide
-- them"; it counts as discovered if any of its points (middle, corners) is
local function ApplyTerrainTile(tex)
    local unseen = false
    for _, p in ipairs(tex.points) do
        local state = Art.Exploration(p[1], p[2])
        if state == "seen" then unseen = false break end
        if state == "unseen" then unseen = true end
    end
    Paint(tex, unseen)
end

-- a city's own map: dimmed or hidden while you have not discovered its place on its zone's map
local function ApplyCity(mapID)
    local undiscovered = Art.CityExploration(mapID) == "unseen"
    for _, tex in ipairs(cities[mapID].tiles) do Paint(tex, undiscovered) end
end

local function BuildCity(mapID)
    local f = Layer(cityRoot, cityRoot:GetFrameLevel() + 1)
    f.tiles = Tiles(f, mapID, "ARTWORK", 0, Mask(f, mapID, "city"))
    cities[mapID] = f
    ApplyCity(mapID)
    return f
end

function Art.Init(canvas)
    local base = canvas:GetFrameLevel()
    worldFrame = Layer(canvas, base + 1)
    contFrame = Layer(canvas, base + 2)
    zoneRoot = Layer(canvas, base + 3)          -- its zones' halos, cores and overlays: + 1, + 2, + 3
    isleRoot = Layer(canvas, base + 3)          -- the isles' (as the zones', never faded)
    terrainRoot = Layer(canvas, base + 8)
    cityRoot = Layer(canvas, base + 9)          -- its cities: + 1
    Art.InitCaves(Layer(canvas, base + 10))     -- the land dimmed under the caves; the caves: + 1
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

-- the first and last row (or column) of a world's 64 that a stretch of it (yards) reaches into
local function Rows(a, b)
    return math.max(0, math.floor(32 - math.max(a, b) / Geo.ADT)), math.min(63, math.floor(32 - math.min(a, b) / Geo.ADT))
end

-- the tiles in view: wanted[instance * 4096 + row * 64 + column] = its file (kept between updates: no garbage)
local wanted = {}
local function FindTiles(u0, v0, u1, v1)
    local count = 0
    for instance in pairs(ns.WORLD_TRANSFORM) do
        local files = ns.MINIMAP[instance]
        local north, west = Geo.ToYards(instance, u0, v0)
        local south, east = Geo.ToYards(instance, u1, v1)
        local row0, row1 = Rows(north, south)
        local col0, col1 = Rows(west, east)
        if files and (row1 - row0 + 1) * (col1 - col0 + 1) <= MAX_TILES then
            for row = row0, row1 do
                for col = col0, col1 do
                    local fileID = files[row * 64 + col]
                    if fileID and count < MAX_TILES then
                        count = count + 1
                        wanted[instance * 4096 + row * 64 + col] = fileID
                    end
                end
            end
        end
    end
end

local function UpdateTerrain(u0, v0, u1, v1, alpha)
    wipe(wanted)
    if alpha > 0.01 then FindTiles(u0, v0, u1, v1) end
    for key, tex in pairs(terrain) do
        if not wanted[key] then
            tex:Hide()
            terrain[key] = nil
            terrainPool[#terrainPool + 1] = tex
        end
    end
    for key, fileID in pairs(wanted) do
        if not terrain[key] then
            local instance, row, col = math.floor(key / 4096), math.floor(key % 4096 / 64), key % 64
            local u, v = Geo.FromYards(instance, (32 - row) * Geo.ADT, (32 - col) * Geo.ADT)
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
function Art.Stats() return ns.Count(zones), ns.Count(cities), ns.Count(terrain) end

function Art.Update()
    if not worldFrame then return end
    local left, top, right, bottom = ns.Map.ViewRect()
    local vl, vt, vr, vb = left, top, right, bottom
    local z, k = ns.Map.Zoom(), ns.Map.K()
    -- a margin around the view, so panning finds the next zone already there
    local mx, my = (right - left) * 0.25, (bottom - top) * 0.25
    left, top, right, bottom = left - mx, top - my, right + mx, bottom + my
    local u0, v0, u1, v1 = left / W, top / H, right / W, bottom / H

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
            local inView = Geo.Meets(id, u0, v0, u1, v1)
            local zone = zones[id] or inView and BuildZone(id)
            if zone then
                zone.halo:SetShown(inView)
                zone.core:SetShown(inView)
                zone.over:SetShown(inView)
            end
        end
    end
    -- cities: once their own map is a few hundred pixels across on screen
    for id, d in pairs(ns.MAPS) do
        if d[1] == "city" then
            local l, r = Geo.Rect(id)
            local a = Smooth(260, 480, (r - l) * W * k) * zoneA
            local inView = a > 0.01 and Geo.Meets(id, u0, v0, u1, v1)
            local city = cities[id] or inView and BuildCity(id)
            if city then
                city:SetAlpha(a)
                city:SetShown(inView)
            end
        end
    end
    local terrainA = ns.Opt("minimap") and Smooth(11, 18, z) or 0
    UpdateTerrain(u0, v0, u1, v1, terrainA)
    Art.UpdateCaves(vl, vt, vr, vb, left, top, right, bottom)
end

ns.On("ZMAP_VIEW", Art.Update)

-- the zones, cities and terrain as the exploration and the option stand now
local function ApplyAll()
    for id in pairs(zones) do ApplyZone(id) end
    for id in pairs(cities) do ApplyCity(id) end
    for _, tex in pairs(terrain) do ApplyTerrainTile(tex) end
end

ns.On("MAP_EXPLORATION_UPDATED", function()
    Art.ForgetExploration()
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
    Art.ForgetExploration()   -- (it may have changed while the map was closed)
    ApplyAll()
end)
