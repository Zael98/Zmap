-- The view: which part of the stitched map shows (Art.lua draws it, Pins.lua puts things on it), and how it moves. The
-- wheel zooms at the cursor, dragging pans, "go there" glides, and it follows you until you look elsewhere. The window
-- it is in is MapWindow.lua's.
local _, ns = ...
local L, Geo = ns.L, ns.Geo
local Map = {}
ns.Map = Map

local W, H = Geo.W, Geo.H
local MIN_ZOOM, MAX_ZOOM = 1, 128  -- 1: the world's map just fills the window (128: a small cave fills it)
local WHEEL = 1.35           -- zoom per wheel notch
local EASE = 14              -- how fast the zoom eases towards its goal (per second)
local GLIDE = 0.5            -- seconds a "go there" takes
local CLICK_PX = 4           -- a press that moves less than this is a click, not a drag

local viewport, canvas
local edgeW, edgeH           -- what the window's edges and bars take of it
local view = { x = W / 2, y = H / 2, z = 1 }
local zoomGoal               -- { z, ax, ay (world point held still), px, py (where it stays in the viewport) }
local glide                  -- { x0, y0, z0, x1, y1, z1, t }
local drag                   -- { px, py, x, y, moved }
local following = false
local viewDirty, sinceView = false, 0
local lastK

--------------------------------------------------------------------------------------------------------------
-- The view
--------------------------------------------------------------------------------------------------------------

-- the viewport's size; before the game has laid it out (the first show), the window's less its bars
local function ViewSize()
    local vw, vh = viewport:GetSize()
    if not (vw and vw >= 1 and vh and vh >= 1) then
        local fw, fh = Map.Frame():GetSize()
        if not (fw and fw >= 1) then fw, fh = UIParent:GetSize() end
        vw, vh = fw - edgeW, fh - edgeH
    end
    return vw, vh
end

-- viewport units per world unit at zoom 1: the world's map covering the whole window (cropped to its shape
-- rather than leaving empty space beside it)
local function Fit()
    local vw, vh = ViewSize()
    return math.max(vw / W, vh / H)
end

-- viewport units per world unit
function Map.K() return Fit() * view.z end
function Map.Zoom() return view.z end
function Map.Canvas() return canvas end

-- the part of the map in view, in world units: left, top, right, bottom
function Map.ViewRect()
    local vw, vh = ViewSize()
    local k = Map.K()
    local hw, hh = vw / (2 * k), vh / (2 * k)
    return view.x - hw, view.y - hh, view.x + hw, view.y + hh
end

-- the cursor: in the viewport (its units from the top left), then on the map (world units)
function Map.Cursor()
    local cx, cy = GetCursorPosition()
    local s = viewport:GetEffectiveScale()
    local px, py = cx / s - viewport:GetLeft(), viewport:GetTop() - cy / s
    local vw, vh = ViewSize()
    local k = Map.K()
    return px, py, view.x + (px - vw / 2) / k, view.y + (py - vh / 2) / k
end

function Map.CursorUV()
    local _, _, x, y = Map.Cursor()
    return x / W, y / H
end

local applied = {}   -- the view the canvas was last set to
local function ApplyView()
    view.z = math.max(MIN_ZOOM, math.min(MAX_ZOOM, view.z))
    local vw, vh = ViewSize()
    local k = Map.K()
    if not (k > 0) then return end   -- (not laid out yet)
    -- the map always fills the window: neither zooming out nor dragging brings its edges into view
    local hw, hh = vw / (2 * k), vh / (2 * k)
    view.x = math.max(hw, math.min(W - hw, view.x))
    view.y = math.max(hh, math.min(H - hh, view.y))
    -- (following someone standing still: nothing moved, so nothing for the layers to redo)
    if view.x == applied.x and view.y == applied.y and k == applied.k and vw == applied.vw and vh == applied.vh then return end
    applied.x, applied.y, applied.k, applied.vw, applied.vh = view.x, view.y, k, vw, vh
    canvas:SetScale(k)
    canvas:ClearAllPoints()
    canvas:SetPoint("TOPLEFT", viewport, "TOPLEFT", vw / (2 * k) - view.x, -(vh / (2 * k) - view.y))
    if k ~= lastK then
        lastK = k
        ns.Pins.Layout()   -- right away: icons keep their size on screen as the canvas scales
    end
    viewDirty = true
end

function Map.SetView(x, y, z)
    view.x, view.y, view.z = x, y, z or view.z
    zoomGoal, glide = nil, nil
    ApplyView()
end

-- the zoom at which a rectangle (l, r, t, b on 947), or a map's, fills the view
local function ZoomForRect(l, r, t, b, share)
    local vw, vh = ViewSize()
    return math.min(vw / ((r - l) * W), vh / ((b - t) * H)) * (share or 0.9) / Fit()
end

function Map.ZoomFor(mapID, share)
    local l, r, t, b = Geo.Rect(mapID)
    if not l then return view.z end
    return ZoomForRect(l, r, t, b, share)
end

-- glide to a point (u, v) at a zoom
function Map.GoTo(u, v, z)
    z = math.max(MIN_ZOOM, math.min(MAX_ZOOM, z or view.z))
    glide = { x0 = view.x, y0 = view.y, z0 = view.z, x1 = u * W, y1 = v * H, z1 = z, t = 0 }
    zoomGoal = nil
    following = false
end

-- glide to a point, as close as you are, or closer in: at least to that zoom
function Map.Show(u, v, zoom) Map.GoTo(u, v, math.max(view.z, zoom or 6)) end

function Map.GoToMap(mapID)
    local l, r, t, b = Geo.Rect(mapID)
    if l then Map.GoTo((l + r) / 2, (t + b) / 2, Map.ZoomFor(mapID)) end
end

-- ease to a zoom, a point (world units) held still where it is in the viewport (px, py; nil: brought to its middle)
function Map.ZoomAt(x, y, z, px, py)
    local vw, vh = ViewSize()
    zoomGoal = { z = math.max(MIN_ZOOM, math.min(MAX_ZOOM, z)), ax = x, ay = y, px = px or vw / 2, py = py or vh / 2 }
    glide = nil
end

-- The zoom you like in each zone, kept as how far past fitting the whole zone it is (so it holds whatever the window's
-- size): the map opens at it there. A big zone fitted whole (the Barrens) is too far out to read its roads.
local FIT = 0.85
local function ZoneZoom(mapID)
    local fit = Map.ZoomFor(mapID, FIT)
    local ratio = ns.db.zoneZoom and ns.db.zoneZoom[mapID]
    return fit * math.max(0.5, math.min(8, ratio or 1))
end

-- on closing: the zoom you left, for the zone you are in, when you are still in view (not browsing elsewhere)
local function RememberZoneZoom()
    local u, v, mapID = Geo.UnitPosition("player")
    if not (u and mapID and Geo.Kind(mapID) == "zone") then return end
    local l, t, r, b = Map.ViewRect()
    if u * W < l or u * W > r or v * H < t or v * H > b then return end
    ns.db.zoneZoom = ns.db.zoneZoom or {}
    ns.db.zoneZoom[mapID] = view.z / Map.ZoomFor(mapID, FIT)
end

-- center on the player (at their zone's zoom, when opening) and keep following them until the map is dragged
function Map.CenterOnPlayer(fitZone)
    local u, v, mapID = Geo.UnitPosition("player")
    local z = math.max(view.z, 2.5)
    if u then
        if fitZone then z = Geo.Kind(mapID) == "zone" and ZoneZoom(mapID) or Map.ZoomFor(mapID, FIT) end
        -- underground (indoors, in a cave's box): the cave's own map, surfaced
        local cave, l, r, t, b = nil
        if fitZone and IsIndoors and IsIndoors() and ns.Opt("caves") then cave, l, r, t, b = ns.Art.CaveAt(u, v) end
        if cave then z = ZoomForRect(l, r, t, b, 1) end
    else
        u, v = Geo.OnTram()   -- the Deeprun Tram has no map, but you are on its line: the whole ride in view
        if not u then
            -- (asked for with Center: say why; opening the map, its bottom bar says it)
            if not fitZone then ns.Print(L.NO_POSITION) end
            return false
        end
        if fitZone then
            local a, b = ns.TRAM[1], ns.TRAM[2]
            local u1, v1 = Geo.FromYards(a[1], a[2], a[3])
            local u2, v2 = Geo.FromYards(b[1], b[2], b[3])
            -- (half the window: you are at the middle of it, anywhere along the line)
            z = ZoomForRect(math.min(u1, u2), math.max(u1, u2), math.min(v1, v2), math.max(v1, v2), 0.45)
        end
    end
    Map.SetView(u * W, v * H, z)
    following = true
    return true
end

function Map.Following() return following end
function Map.StopFollowing() following = false end

-- the player module calls this as they move
function Map.Follow(u, v)
    if following and not drag and not glide then
        if zoomGoal then
            zoomGoal.ax, zoomGoal.ay = u * W, v * H
            local vw, vh = ViewSize()
            zoomGoal.px, zoomGoal.py = vw / 2, vh / 2
        else
            view.x, view.y = u * W, v * H
            ApplyView()
        end
    end
end

--------------------------------------------------------------------------------------------------------------
-- As the mouse and the time move it
--------------------------------------------------------------------------------------------------------------

-- the wheel: nearer or farther, the point under the cursor held still
function Map.Wheel(delta)
    local px, py, x, y = Map.Cursor()
    following = false   -- you are looking somewhere: the view stops following you
    Map.ZoomAt(x, y, (zoomGoal and zoomGoal.z or view.z) * WHEEL ^ delta, px, py)
end

-- a press on it, that may turn into a drag; let go: whether it did
function Map.Grab()
    local px, py = Map.Cursor()
    drag = { px = px, py = py, x = view.x, y = view.y }
    glide = nil
end
function Map.LetGo()
    local moved = drag and drag.moved
    drag = nil
    return moved
end

-- every frame: dragged, zooming, gliding
function Map.Move(elapsed)
    local changed = false
    if drag then
        local px, py = Map.Cursor()
        if not drag.moved and (math.abs(px - drag.px) > CLICK_PX or math.abs(py - drag.py) > CLICK_PX) then
            drag.moved = true
            following = false
        end
        if drag.moved then
            local k = Map.K()
            view.x = drag.x - (px - drag.px) / k
            view.y = drag.y - (py - drag.py) / k
            changed = true
        end
    end
    if zoomGoal then
        local z = view.z * (zoomGoal.z / view.z) ^ math.min(1, elapsed * EASE)
        if math.abs(z / zoomGoal.z - 1) < 0.002 then z = zoomGoal.z end
        view.z = z
        local vw, vh = ViewSize()
        local k = Fit() * z
        view.x = zoomGoal.ax - (zoomGoal.px - vw / 2) / k
        view.y = zoomGoal.ay - (zoomGoal.py - vh / 2) / k
        if z == zoomGoal.z then zoomGoal = nil end
        changed = true
    end
    if glide then
        glide.t = glide.t + elapsed
        local p = math.min(1, glide.t / GLIDE)
        local e = p * p * (3 - 2 * p)
        view.x = glide.x0 + (glide.x1 - glide.x0) * e
        view.y = glide.y0 + (glide.y1 - glide.y0) * e
        view.z = glide.z0 * (glide.z1 / glide.z0) ^ e
        if p >= 1 then glide = nil end
        changed = true
    end
    if changed then ApplyView() end
    sinceView = sinceView + elapsed
    if viewDirty and sinceView > 0.05 then   -- the layers cull and rebuild at most 20 times a second
        viewDirty, sinceView = false, 0
        ns.Fire("ZMAP_VIEW")
    end
end

--------------------------------------------------------------------------------------------------------------
-- As the window opens, changes and closes (MapWindow.lua)
--------------------------------------------------------------------------------------------------------------

function Map.Init(viewportFrame, canvasFrame, width, height)
    viewport, canvas, edgeW, edgeH = viewportFrame, canvasFrame, width, height
end

-- opened: on you, or where you left it
function Map.StartView()
    lastK = nil
    local opened = false
    if ns.Opt("openOn") == "player" or not ns.db.view then
        opened = Map.CenterOnPlayer(true)
    end
    if not opened then
        local saved = ns.db.view
        if saved then Map.SetView(saved.x, saved.y, saved.z) else Map.SetView(W / 2, H / 2, 1) end
    end
end

-- another size: all laid out again
function Map.LayoutView()
    lastK = nil
    ApplyView()
end

-- closed: kept for the next time
function Map.KeepView()
    drag, zoomGoal, glide = nil, nil, nil
    ns.db.view = { x = view.x, y = view.y, z = view.z }
    RememberZoneZoom()
end
