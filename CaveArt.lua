-- Caves (Data/Caves.lua: Blizzard's micro maps) at their place, their whole picture without its frame (a
-- mask cut to the cave's shape left parts of it out): zoom right in on one and it surfaces, the land above
-- it dimmed; zoom back out and it sinks
local _, ns = ...
local Geo, Art = ns.Geo, ns.Art
local W, H = Geo.W, Geo.H
local Smooth, Layer, TilesAt, MaskAt = Art.Smooth, Art.Layer, Art.TilesAt, Art.MaskAt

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
function Art.UpdateCaves(vl, vt, vr, vb, left, top, right, bottom)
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

-- root: the layer they are drawn on (Art.Init)
function Art.InitCaves(root)
    caveRoot = root
    caveDim = caveRoot:CreateTexture(nil, "BACKGROUND")
    caveDim:SetColorTexture(0.05, 0.035, 0.02, 1)
end
