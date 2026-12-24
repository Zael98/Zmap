-- The lines of the boats, zeppelins and airships, from dock to dock, as the game's own loading screens draw them: red
-- dots along a smooth curve, over the open sea the same one (Data/Places.lua's ns.SAILINGS). Transports.lua adds those shown.
local _, ns = ...
local Geo = ns.Geo
local W, H = Geo.W, Geo.H
local S = {}
ns.Sailings = S

local P = ns.Pins.New("sailings", { level = 1, minZoom = 1.3, cull = true, zoomRefresh = true })

local DOT = "Interface\\Glues\\LoadingScreens\\DynamicElements"   -- the loading screen's own (its dot: lower left)
local SIZE = 9          -- pixels a dot takes on screen (a good half of it red, the rest its shadow)
local GAP = 9           -- pixels from dot to dot, at least; twice that at most: then there is one more in between
local APART = 8         -- pixels between the dots of two lines: closer together they share one row of dots
local STEP = 64         -- world units from dot to dot before any is put in between
local PARTS = 12        -- pieces a curve has between two of its points

-- a smooth curve (Catmull-Rom, as the loading screen's) through points { u1, v1, u2, v2, ... }: many of them
local function Curve(points)
    local n, out = #points / 2, { points[1], points[2] }
    local function At(i, k) return points[2 * math.max(1, math.min(n, i)) - 2 + k] end
    for i = 1, n - 1 do
        for part = 1, PARTS do
            local f = part / PARTS
            for k = 1, 2 do
                local a, b, c, d = At(i - 1, k), At(i, k), At(i + 1, k), At(i + 2, k)
                out[#out + 1] = b + f / 2 * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a)))
            end
        end
    end
    return out
end

-- a transport's lines: { { dock from, dock to, curve { u1, v1, u2, v2, ... } }, ... } (straight from dock to dock when
-- the data has none for it), made once
local made = {}
function S.Lines(t)
    if made[t] then return made[t] end
    local legs, docks, out = ns.SAILINGS[t[3]], t[5], {}
    if not legs then
        legs = {}
        for i = 1, #docks - 1 do legs[i] = { i, i + 1, {} } end
    end
    for i, leg in ipairs(legs) do
        local a, b = docks[leg[1]], docks[leg[2]]
        local points = { Geo.FromYards(a[1], a[2], a[3]) }
        for _, p in ipairs(leg[3]) do points[#points + 1] = p end
        points[#points + 1], points[#points + 2] = Geo.FromYards(b[1], b[2], b[3])
        out[i] = { a, b, Curve(points) }
    end
    made[t] = out
    return out
end

-- for the route planner: the line between two docks { instance, x, y } of a transport (nil: there is none)
function S.Between(from, to)
    local function Is(dock, place) return dock[1] == place.instance and dock[2] == place.x and dock[3] == place.y end
    for _, t in ipairs(ns.TRANSPORTS) do
        for _, line in ipairs(S.Lines(t)) do
            local a, b = line[1], line[2]
            -- (one that goes back and forth has one line for both)
            if Is(a, from) and Is(b, to) or #t[5] == 2 and Is(a, to) and Is(b, from) then return line[3] end
        end
    end
end

-- the lines on the map: { { x, y, how far along it } (world units), ... } each
local ways = {}
function S.Clear() wipe(ways) end
function S.Update() P:Update() end

function S.Add(line)
    if not line.way then
        local curve, way, far = line[3], {}, 0
        for k = 1, #curve - 1, 2 do
            local x, y, last = curve[k] * W, curve[k + 1] * H, way[#way]
            if last then far = far + math.sqrt((x - last[1]) ^ 2 + (y - last[2]) ^ 2) end
            way[#way + 1] = { x, y, far }
        end
        line.way = way
    end
    ways[#ways + 1] = line.way
end

local dots, used = {}, 0
local first = {}   -- [cell of the map] = the last dot put there, whose `before` is the one before it there

-- a dot at (x, y), unless there is one closer than `apart` (another line's: a line's own are GAP away)
local function Dot(x, y, size, alpha, apart)
    local cx, cy = math.floor(x / apart), math.floor(y / apart)
    for gx = cx - 1, cx + 1 do
        for gy = cy - 1, cy + 1 do
            local other = first[gx * 1048576 + gy]
            while other do
                if (other.x - x) ^ 2 + (other.y - y) ^ 2 < apart * apart then return end
                other = other.before
            end
        end
    end
    used = used + 1
    local dot = dots[used]
    if not dot then
        dot = { icon = P.frame:CreateTexture(nil, "ARTWORK") }
        dot.icon:SetTexture(DOT, nil, nil, "TRILINEAR")
        dot.icon:SetTexCoord(11 / 128, 51 / 128, 75 / 128, 115 / 128)
        if dot.icon.SetSnapToPixelGrid then   -- (they would quiver against each other as the map moves)
            dot.icon:SetSnapToPixelGrid(false)
            dot.icon:SetTexelSnappingBias(0)
        end
        dots[used] = dot
    end
    local cell = cx * 1048576 + cy
    dot.x, dot.y, dot.before = x, y, first[cell]
    first[cell] = dot
    dot.icon:SetSize(size, size)
    dot.icon:SetPoint("CENTER", P.frame, "TOPLEFT", x, -y)
    dot.icon:SetAlpha(alpha)
    dot.icon:Show()
end

function P:Refresh()
    local before = used
    used = 0
    wipe(first)
    local k = ns.Map.K()
    local u0, v0, u1, v1 = ns.Pins.ViewBox()
    local left, top, right, bottom = u0 * W, v0 * H, u1 * W, v1 * H
    -- closer in, one more dot between every two (those there stay where they are); the new ones fade in
    local step = STEP
    while step * k >= 2 * GAP do step = step / 2 end
    local new = math.min(1, (step * k / GAP - 1) / 0.4)
    for _, way in ipairs(ways) do
        for i = 1, #way - 1 do
            local a, b = way[i], way[i + 1]
            if math.max(a[1], b[1]) >= left and math.min(a[1], b[1]) <= right and math.max(a[2], b[2]) >= top
                and math.min(a[2], b[2]) <= bottom then
                for n = math.ceil(a[3] / step), math.ceil(b[3] / step) - 1 do
                    local f = (n * step - a[3]) / (b[3] - a[3])
                    local x, y = a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f
                    if x >= left and x <= right and y >= top and y <= bottom then
                        Dot(x, y, SIZE / k, n % 2 == 0 and 1 or new, APART / k)
                    end
                end
            end
        end
    end
    for i = used + 1, before do dots[i].icon:Hide() end
end
