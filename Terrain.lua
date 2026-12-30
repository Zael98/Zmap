-- The terrain: the minimap's tiles, the real ground from above, when zoomed in close.
local _, ns = ...
local Geo, Art = ns.Geo, ns.Art
local W, H = Geo.W, Geo.H

local MAX_TILES = 90       -- minimap tiles at once (more means we are too far out for them anyway)
local SEAM = 1 + 1 / 256   -- the tiles overlap by a hair, so no seam shows between them

local terrainRoot
local terrain, terrainPool = {}, {}   -- [tile key] = texture in use; spare textures

-- a terrain tile where you have not been follows "Unexplored areas" like the map: dimmed, or not shown with "hide
-- them"; it counts as discovered if any of its points (middle, corners) is
local function PaintTile(tex)
    local unseen = false
    for _, p in ipairs(tex.points) do
        local state = Art.Exploration(p[1], p[2])
        if state == "seen" then unseen = false break end
        if state == "unseen" then unseen = true end
    end
    Art.Paint(tex, unseen)
end

-- all of them, as the exploration and the option stand now
function Art.PaintTerrain()
    for _, tex in pairs(terrain) do PaintTile(tex) end
end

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

-- the tiles in view, as solid as the zoom says (Art.Update)
function Art.UpdateTerrain(u0, v0, u1, v1, alpha)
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
            PaintTile(tex)
            terrain[key] = tex
        end
    end
    terrainRoot:SetAlpha(alpha)
    terrainRoot:SetShown(alpha > 0.01)
end

function Art.CountTerrain() return ns.Count(terrain) end

-- root: the layer they are drawn on (Art.Init)
function Art.InitTerrain(root) terrainRoot = root end
