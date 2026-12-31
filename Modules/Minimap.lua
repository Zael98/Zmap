-- Zmap on the minimap: the destination (at the edge while it is farther than the minimap shows), your pins,
-- the quest givers and your quests' objectives. Herbs and ore are the game's own tracking's (Find Herbs, Find
-- Minerals): it shows those there to gather now, the data only every place where one can grow.
local _, ns = ...
local Geo = ns.Geo
local MM = {}
ns.MinimapPins = MM

-- yards across the minimap at each zoom level (the game's own sizes), outdoors and indoors
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR = { [0] = 300, 240, 180, 120, 80, 50 }
local MAX = 60
local MAX_DANGERS = 40   -- (Hardcore.lua's)

local frame, pool, used = nil, {}, {}

local function Pin()
    local pin = table.remove(pool)
    if not pin then
        pin = CreateFrame("Frame", nil, frame)
        pin:SetSize(12, 12)
        pin.icon = pin:CreateTexture(nil, "OVERLAY")
        pin.icon:SetAllPoints()
    end
    pin:Show()
    used[#used + 1] = pin
    return pin
end

local function Clear()
    for i = #used, 1, -1 do
        used[i]:Hide()
        pool[#pool + 1] = used[i]
        used[i] = nil
    end
end

-- where a world point (yards) falls on the minimap: x, y from its centre (pixels), and whether it is inside
local function Place(px, py, wx, wy, scale, facing, radius, square)
    local east, north = -(wy - py) * scale, (wx - px) * scale
    if facing then   -- the minimap turns with you: what is ahead is up
        local c, s = math.cos(-facing), math.sin(-facing)
        east, north = east * c - north * s, east * s + north * c
    end
    local inside
    if square then
        inside = math.max(math.abs(east), math.abs(north)) <= radius
    else
        inside = east * east + north * north <= radius * radius
    end
    return east, north, inside
end

-- What the pins were drawn for: while it holds (and for a second at most) they stay as they are. IsNew: whether
-- anything of it has changed (then it is what they are drawn for now)
local drawn, drawnFor = {}, 0
local REDRAW = 1
local function IsNew(...)
    local new = false
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        if drawn[i] ~= value then drawn[i], new = value, true end
    end
    return new
end

local WHITE, GOLD = { 1, 1, 1 }, { 1, 0.82, 0 }
-- the view being drawn (set by Update for Show)
local px, py, instance, scale, facing, radius, square, reach, count

-- a pin at a world point (u, v), on the minimap if it is there; at its edge too with edge (the destination). A
-- mark keeps its yards (wx, wy) once worked out.
local function Show(u, v, atlas, size, color, mark, edge)
    if count >= MAX then return end
    local wx, wy
    if mark then
        if not mark.wx then mark.wx, mark.wy = Geo.ToYards(instance, u, v) end
        wx, wy = mark.wx, mark.wy
    else
        wx, wy = Geo.ToYards(instance, u, v)
    end
    if not wx then return end
    if not edge and (wx - px) ^ 2 + (wy - py) ^ 2 > reach then return end
    local x, y, inside = Place(px, py, wx, wy, scale, facing, radius, square)
    if not inside then
        if not edge then return end
        local d = math.sqrt(x * x + y * y)   -- the destination waits at the edge, towards it
        x, y = x / d * radius, y / d * radius
    end
    count = count + 1
    local pin = Pin()
    pin.icon:SetAtlas(atlas)
    pin.icon:SetVertexColor(color[1], color[2], color[3])
    pin:SetSize(size, size)
    pin:SetPoint("CENTER", frame, "CENTER", x, y)
end

-- With "Blizzard: tracking" on: the quest the game leads you to. Its own arrow on the minimap leads to one that it
-- places; to one it does not, a golden mark (at the edge while it is far), where the data has it nearest to you (looked
-- for once a second).
local goal = { age = 0 }
local function Goal(elapsed)
    local id = ns.Opt("gameTracks") ~= "off" and ns.QuestMap.Tracked()
    if not id or ns.PlacesOf(id) then return end
    goal.age = goal.age + elapsed
    if goal.quest ~= id or goal.age >= REDRAW then
        goal.quest, goal.age, goal.mark = id, 0, ns.QuestMap.Closest(id) or nil
    end
    return goal.mark
end

local function Update(elapsed)
    elapsed = elapsed or REDRAW
    local pins = ns.db and ns.Opt("minimapPins")   -- (without them the quest you are led to is still marked)
    local dangers = ns.db and ns.Hardcore.On("hcMinimap")   -- (Hardcore.lua: only in Hardcore)
    local on = ns.db and (pins or dangers or ns.Opt("gameTracks") ~= "off") and Minimap:IsVisible()
    if on then
        px, py, instance = Geo.PlayerYards()
        on = px and Geo.Instance(Geo.Here()) == instance
    end
    if not on then
        Clear()
        wipe(drawn)
        return
    end
    local zoom = Minimap:GetZoom() or 0
    local indoors = IsIndoors and IsIndoors() and true or false
    local width = Minimap:GetWidth()
    facing = GetCVar and GetCVar("rotateMinimap") == "1" and Geo.Facing() or nil
    square = GetMinimapShape and GetMinimapShape() == "SQUARE"
    local target = pins and ns.Arrow.Target()
    local tracked = Goal(elapsed)
    local fromData = ns.Opt("dataMarks") ~= "off"
    local quests = pins and ns.Opt("minimapQuests") and (ns.Opt("available") or fromData)
    local givers, objectives, version
    if quests then
        givers, version = ns.QuestMap.In("givers", instance)
        objectives = ns.QuestMap.In("objectives", instance)
    end
    drawnFor = drawnFor + elapsed
    local hardcore = dangers and ns.Hardcore.Version()
    if not IsNew(instance, px, py, zoom, indoors, width, facing, square, target, tracked, version, hardcore)
        and drawnFor < REDRAW then return end
    drawnFor = 0

    Clear()
    local yards = (indoors and INDOOR or OUTDOOR)[zoom] or OUTDOOR[0]
    scale, radius = width / yards, width / 2 - 6
    reach = (yards / 2) ^ 2 * 1.5   -- (squared yards: what could be on the minimap)
    count = 0

    if target and target.instance == instance then
        Show(target.u, target.v, "Waypoint-MapPin-Tracked", 16, WHITE, nil, true)
    end
    if tracked and Geo.Instance(tracked.m) == instance then
        Show(tracked.u, tracked.v, tracked.turnIn and "QuestTurnin" or "UI-QuestPoi-QuestNumber-SuperTracked", 16, WHITE, nil, true)
    end
    if dangers then   -- (before the quests, what can kill you, but leaving room for your pins and quests)
        for _, d in ipairs(ns.Hardcore.Around(instance, px, py, yards)) do
            if count >= MAX_DANGERS then break end
            Show(d.u, d.v, "WhiteCircle-RaidBlips", d.tier == "high" and 7 or 10, ns.Hardcore.Color(d.tier), d)
        end
    end
    for _, p in pairs(pins and ns.db.pins or {}) do
        local u, v = Geo.ToWorld(p.m, p.x, p.y)
        if u and Geo.Instance(p.m) == instance then Show(u, v, "Waypoint-MapPin-Untracked", 14, GOLD) end
    end
    if quests and ns.Opt("available") then
        local trivial = ns.Opt("trivial")
        for _, mark in ipairs(givers) do
            if not mark.trivial or trivial then Show(mark.u, mark.v, "QuestNormal", 14, WHITE, mark) end
        end
    end
    if quests and fromData then
        for _, mark in ipairs(objectives) do
            if ns.QuestMap.Drawn(mark) then   -- (as on the map)
                if mark.turnIn then
                    Show(mark.u, mark.v, "QuestTurnin", 14, WHITE, mark)
                else
                    Show(mark.u, mark.v, "WhiteCircle-RaidBlips", 8, mark.color, mark)
                end
            end
        end
    end
end

ns.On("PLAYER_LOGIN", function()
    if not Minimap then return end
    frame = CreateFrame("Frame", "ZmapMinimapPins", Minimap)
    frame:SetAllPoints(Minimap)
    frame:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    local Look = ns.Every(0.1, function() Update(0.1) end)
    frame:SetScript("OnUpdate", ns.Guard(function(_, elapsed) Look(elapsed) end))
end)

MM.Update = Update
