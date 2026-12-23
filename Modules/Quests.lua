-- Your quests on the map as the game itself has them, the way Blizzard's map shows them: a mark where each one's
-- objectives are (with its level, as in the quest log) or, once done, where to hand it in ("Blizzard: quest marks"), and
-- its area ("Blizzard: quest areas"). A click opens the quest in Zmap's quest log (QuestPanel.lua; QuestLead.lua).
-- The marks of Zmap's own data are QuestMap.lua's.
local _, ns = ...
local L, Geo = ns.L, ns.Geo

local DARK = { 0.2, 0.1, 0 }
local DIM = 0.25    -- (the other quests' marks, while one stands out)
local P = ns.Pins.New("quests", { level = 50, size = 22, option = "quests", minZoom = 1.5, cull = true })
local A = ns.Pins.New("questAreas", { level = 1, option = "gameAreas", minZoom = 1.5, cull = true })

function P:OnCreate(pin)
    pin.num = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pin.num:SetPoint("CENTER", 0, 0)
end

ns.BlizzardQuestPins = {}   -- the quests the game places: whether each is ready to hand in

-- Where the game places your quests: { [questID] = { { m = uiMapID, x, y, u, v }, ... } }. Every zone is asked once,
-- until your quests change. A zone's list also has the quests of the zones beside it that its map shows: of the same
-- place told twice, the one of the zone it is in stays.
local places
local placedIn = {}   -- [questID] = { [uiMapID] = true }: the zones (and cities) those are in
local SAME = 1   -- canvas units (about 45 yards)

local function Places()
    if places then return places end
    places = {}
    wipe(ns.BlizzardQuestPins)
    wipe(placedIn)
    if not (C_QuestLog and C_QuestLog.GetQuestsOnMap) then return places end
    for _, mapID in ipairs(Geo.Zones()) do
        local ok, list = pcall(C_QuestLog.GetQuestsOnMap, mapID)
        for _, q in ipairs(ok and list or {}) do
            if q.x and q.y then
                local u, v = Geo.ToWorld(mapID, q.x, q.y)
                local mine = places[q.questID] or {}
                places[q.questID] = mine
                local at = #mine + 1
                for i, p in ipairs(mine) do
                    if ((p.u - u) * Geo.W) ^ 2 + ((p.v - v) * Geo.H) ^ 2 < SAME * SAME then
                        at = Geo.ZoneAt(u, v) == mapID and i or nil
                        break
                    end
                end
                if at then mine[at] = { m = mapID, x = q.x, y = q.y, u = u, v = v } end
                ns.BlizzardQuestPins[q.questID] = C_QuestLog.IsComplete and C_QuestLog.IsComplete(q.questID) == true
            end
        end
    end
    for id, mine in pairs(places) do
        local zones = {}
        placedIn[id] = zones
        for _, p in ipairs(mine) do
            zones[p.m] = true
            zones[Geo.ZoneAt(p.u, p.v) or p.m] = true
            zones[Geo.CityAt(p.u, p.v) or p.m] = true
        end
    end
    return places
end
function ns.PlacesOf(id) return Places()[id] end
function ns.PlacedIn(id, mapID) return Places()[id] ~= nil and placedIn[id][mapID] == true end

-- a quest pointed at in the log: the others' marks dim
local function Dim()
    local pointed = ns.QuestMap.Highlighted()
    for _, pin in ipairs(P.active) do pin:SetAlpha(pointed and pin.questID ~= pointed and DIM or 1) end
end

function P:Refresh()
    self:ReleaseAll()
    local u0, v0, u1, v1 = ns.Pins.ViewBox()
    local tracked = ns.QuestMap.Tracked()
    for id, list in pairs(Places()) do
        local done, gold = ns.BlizzardQuestPins[id], id == tracked
        -- (its level in the colour of how hard it is, as in the quest log; dark on the golden mark)
        local level, color = ns.QuestPanel.Level(id)
        if gold then color = DARK end
        for _, q in ipairs(ns.QuestMap.Shown(id) and list or {}) do
            if q.u > u0 and q.u < u1 and q.v > v0 and q.v < v1 then
                local pin = self:Acquire()
                if done then
                    pin.icon:SetAtlas("QuestTurnin")
                    pin.num:SetText("")
                else
                    pin.icon:SetAtlas(gold and "UI-QuestPoi-QuestNumber-SuperTracked" or "UI-QuestPoi-QuestNumber")
                    pin.num:SetText(level or "...")
                end
                pin.num:SetTextColor(color[1], color[2], color[3])
                pin.questID, pin.mapID, pin.x, pin.y = id, q.m, q.x, q.y
                self:Place(pin, q.u, q.v)
            end
        end
    end
    Dim()
end

--------------------------------------------------------------------------------------------------------------
-- The quests' areas: the game draws them, as on Blizzard's map (a QuestPOIFrame over the zone, set up the way
-- QuestBlobDataProvider.lua does). Every quest's faintly, and as Blizzard's map has it the one that stands out: the
-- quest the game tracks, the one whose details are open, and the one under the mouse, on the map or in the log.
--------------------------------------------------------------------------------------------------------------

local faint, strong = {}, {}   -- the frames, one for each zone in view
local hovered, over            -- the quest of the mark, and of the area, under the mouse

local function NewArea(alpha)
    local ok, f = pcall(CreateFrame, "QuestPOIFrame", nil, ns.Map.Canvas())
    if not (ok and f and f.DrawBlob) then return end   -- (a client without that kind of frame: the marks alone)
    f:SetFillTexture("Interface\\WorldMap\\UI-QuestBlob-Inside")
    f:SetBorderTexture("Interface\\WorldMap\\UI-QuestBlob-Outside")
    f:SetFillAlpha(128 * alpha)
    f:SetBorderAlpha(192 * alpha)
    f:SetBorderScalar(1)
    f:EnableMouse(false)
    f:SetFrameLevel(ns.Art.levelTop - 2)   -- (under the lines and the pins)
    return f
end

-- (GetRect: the game works out where a frame is on screen only when it next lays them out, and would draw the area
-- for the zoom before)
local function Draw(f)
    f:GetRect()
    f:DrawNone()
    for id in pairs(f.quests) do f:DrawBlob(id, true) end
end

-- zones: { [uiMapID] = { [questID] = true, ... }, ... }
local function Show(frames, zones, alpha)
    local n = 0
    for mapID, quests in pairs(zones) do
        local f = frames[n + 1] or NewArea(alpha)
        if not f then break end
        n = n + 1
        frames[n] = f
        local l, r, t, b = Geo.Rect(mapID)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", ns.Map.Canvas(), "TOPLEFT", l * Geo.W, -t * Geo.H)
        f:SetSize((r - l) * Geo.W, (b - t) * Geo.H)
        f:SetMapID(mapID)
        f.map, f.quests = mapID, quests
        f:Show()
        Draw(f)
    end
    for i = n + 1, #frames do
        frames[i]:DrawNone()
        frames[i]:Hide()
    end
end

function A:Refresh()
    local QM = ns.QuestMap
    local u0, v0, u1, v1 = ns.Pins.ViewBox()
    local out = { [QM.Tracked() or 0] = true, [ns.QuestPanel.Details() or 0] = true, [hovered or over or QM.Highlighted() or 0] = true }
    local all, some = {}, {}
    for id, list in pairs(Places()) do
        if out[id] or QM.Shown(id) then
            for _, p in ipairs(list) do
                local l, r, t, b = Geo.Rect(p.m)
                if l < u1 and r > u0 and t < v1 and b > v0 then
                    local zones = out[id] and some or all
                    zones[p.m] = zones[p.m] or {}
                    zones[p.m][id] = true
                end
            end
        end
    end
    Show(faint, all, 0.5)
    Show(strong, some, 1)
end

function A:OnHidden()
    Show(faint, {})
    Show(strong, {})
end

function A:OnLayout()   -- (the map zoomed)
    for _, frames in ipairs({ faint, strong }) do
        for _, f in ipairs(frames) do if f:IsShown() then Draw(f) end end
    end
end

function P:OnEnter(pin) hovered = pin.questID A:Update() end
function P:OnLeave() hovered = nil A:Update() end
function ns.QuestPointed()   -- (in the log: QuestMap.lua)
    Dim()
    A:Update()
end

-- the quest whose area is at a point of the map
local function Under(frames, u, v)
    for _, f in ipairs(frames) do
        if f:IsShown() then
            local x, y = Geo.ToZone(f.map, u, v)
            local id = x > 0 and x < 1 and y > 0 and y < 1 and f:UpdateMouseOverTooltip(x, y)
            if id then return id end
        end
    end
end

local function Describe(id, tip)
    local line, c = ns.QuestPanel.Line(id)
    tip:SetText(line, c[1], c[2], c[3], 1, true)
    if C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) then
        tip:AddLine(L.QUEST_DONE, 0.4, 1, 0.4)
    else
        for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
            if o.text and o.text ~= "" then
                if o.finished then tip:AddLine(o.text, 0.5, 0.5, 0.5, true) else tip:AddLine(o.text, 1, 1, 1, true) end
            end
        end
    end
end

-- the area under the mouse stands out and says whose it is, as on Blizzard's map
ns.On("ZMAP_TICK", function()
    local viewport, id = ns.Map.Frame().viewport, nil
    if A.frame:IsShown() and viewport:IsMouseMotionFocus() then
        local u, v = ns.Map.CursorUV()
        id = Under(strong, u, v) or Under(faint, u, v)
    end
    if id == over then return end
    over = id
    A:Update()
    if id then
        GameTooltip:SetOwner(viewport, "ANCHOR_CURSOR_RIGHT", 5, 2)
        Describe(id, GameTooltip)
        GameTooltip:Show()
    elseif GameTooltip:IsOwned(viewport) then
        GameTooltip:Hide()
    end
end)

-- for /zmap diag: how many of the quests the game places have an area too (some have only a mark): each drawn alone, and
-- the game asked what is under a grid of points
local probe
function ns.CountAreas()
    probe = probe or ns.Map.Canvas() and NewArea(0)
    local f = probe
    if not (f and ns.Map.IsShown()) then return end
    local placed, shaped = 0, 0
    for id, list in pairs(Places()) do
        Show({ f }, { [list[1].m] = { [id] = true } })
        local found = false
        for i = 1, 3600 do
            if f:UpdateMouseOverTooltip((i % 60 + 0.5) / 60, (math.floor((i - 1) / 60) + 0.5) / 60) then found = true break end
        end
        placed, shaped = placed + 1, shaped + (found and 1 or 0)
    end
    f:DrawNone()
    f:Hide()
    return placed, shaped
end

function P:Tooltip(pin, tip)
    Describe(pin.questID, tip)
    tip:AddLine(ns.Opt("gameTracks") ~= "off" and L.QUEST_HINT_TRACK or L.QUEST_HINT, 0.6, 0.6, 0.6, true)
end

function P:OnClick(pin, button)
    if button == "LeftButton" and IsControlKeyDown() then
        ns.Waypoints.Add(pin.mapID, pin.x, pin.y, C_QuestLog.GetTitleForQuestID(pin.questID), { navigate = true, temp = true })
    elseif button == "LeftButton" then
        ns.QuestMap.Click(pin.questID)
    end
end

local function Update()
    P:Update()
    A:Update()
end
local later = ns.Debounce(0.5, Update)
local function Changed()
    places = nil
    later()
end
ns.On("QUEST_LOG_UPDATE", Changed)
ns.On("QUEST_POI_UPDATE", Changed)
ns.On("SUPER_TRACKING_CHANGED", Update)
ns.On("ZMAP_TRACKING", Update)   -- (what you track changed: QuestMap.lua)
ns.On("ZMAP_QUESTS", function() P:Update() end)   -- (the log's order, and so its colours)
ns.On("ZMAP_PANELS", function() A:Update() end)   -- (a quest's details opened or closed)
ns.On("ZMAP_OPTION", function(key) if key == "trackedOnly" then Update() end end)
