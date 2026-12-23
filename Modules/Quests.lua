-- Your quests on the map: where their objectives are (numbered as in your quest log) and, once done,
-- where to hand them in. A click opens the quest in Zmap's quest log (Modules/QuestPanel.lua; QuestMap.Click).
local _, ns = ...
local L, Geo = ns.L, ns.Geo

local WHITE, DARK = { 1, 1, 1 }, { 0.2, 0.1, 0 }
local P = ns.Pins.New("quests", { level = 50, size = 22, option = "quests", minZoom = 1.5, cull = true })

function P:OnCreate(pin)
    pin.num = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pin.num:SetPoint("CENTER", 0, 0)
end

ns.BlizzardQuestPins = {}   -- quests the game itself places (QuestMap.lua does not repeat their hand-in)

-- Where the game places your quests: { [questID] = { { m = uiMapID, x, y, u, v }, ... } }. Every zone is asked once,
-- until your quests change. A zone's list also has the quests of the zones beside it that its map shows: of the same
-- place told twice, the one of the zone it is in stays.
local places
local SAME = 1   -- canvas units (about 45 yards)

local function Places()
    if places then return places end
    places = {}
    wipe(ns.BlizzardQuestPins)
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
                ns.BlizzardQuestPins[q.questID] = C_QuestLog.IsComplete and C_QuestLog.IsComplete(q.questID) == true   -- (its hand-in)
            end
        end
    end
    return places
end

function ns.PlacesOf(id) return Places()[id] end

-- With "Blizzard's quest locations": the game's places of a quest, when it has any. What the data says of that quest
-- then stays off the map (QuestMap.lua); one the game does not place keeps the data's marks.
function ns.GamePlaces(id)
    return ns.Opt("gameQuests") and ns.Opt("quests") and Places()[id] or nil
end

local QuestAreas

function P:Refresh()
    self:ReleaseAll()
    local u0, v0, u1, v1 = ns.Pins.ViewBox()
    local game, tracked = ns.Opt("gameQuests"), ns.QuestMap.Tracked()
    for id, list in pairs(Places()) do
        local done, gold = ns.BlizzardQuestPins[id], id == tracked
        -- (its number: the colour of its line in the quest log, dark on the golden mark)
        local color = gold and DARK or game and ns.QuestMap.Color(id) or WHITE
        for _, q in ipairs(ns.QuestMap.Shown(id) and list or {}) do
            if q.u > u0 and q.u < u1 and q.v > v0 and q.v < v1 then
                local pin = self:Acquire()
                if done then
                    pin.icon:SetAtlas("QuestTurnin")
                    pin.num:SetText("")
                else
                    pin.icon:SetAtlas(gold and "UI-QuestPoi-QuestNumber-SuperTracked" or "UI-QuestPoi-QuestNumber")
                    local index = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id)
                    pin.num:SetText(index or "")
                end
                pin.num:SetTextColor(color[1], color[2], color[3])
                pin.questID, pin.mapID, pin.x, pin.y = id, q.m, q.x, q.y
                self:Place(pin, q.u, q.v)
            end
        end
    end
    QuestAreas()
end

--------------------------------------------------------------------------------------------------------------
-- A quest's area, as Blizzard's map shades it: the game draws it (a QuestPOIFrame over the quest's zone, the way
-- QuestBlobDataProvider.lua sets it up). As there, not every quest's at once: the one the game tracks, or whose
-- details are open in the quest log, and the one under the mouse, on the map or in the log.
--------------------------------------------------------------------------------------------------------------

local areas = {}    -- the frames, one for each zone they are in
local hovered       -- the quest of the mark under the mouse
local DIM = 0.25    -- (the other quests' marks, while one stands out)

local function NewArea()
    local ok, f = pcall(CreateFrame, "QuestPOIFrame", nil, ns.Map.Canvas())
    if not (ok and f and f.DrawBlob) then return end   -- (a client without that kind of frame: the marks alone)
    f:SetFillTexture("Interface\\WorldMap\\UI-QuestBlob-Inside")
    f:SetBorderTexture("Interface\\WorldMap\\UI-QuestBlob-Outside")
    f:SetFillAlpha(128)
    f:SetBorderAlpha(192)
    f:SetBorderScalar(1)
    f:EnableMouse(false)
    f:SetFrameLevel(ns.Art.levelTop - 2)   -- (under the lines and the pins)
    areas[#areas + 1] = f
    return f
end

-- (GetRect: the game works out where a frame is on screen only when it next lays them out, and would draw the area
-- for the zoom before)
local function Draw(f)
    f:GetRect()
    f:DrawNone()
    for id in pairs(f.quests) do f:DrawBlob(id, true) end
end

function QuestAreas()
    local zones, byZone = {}, {}
    local function Add(id)
        for _, p in ipairs(id and ns.GamePlaces(id) or {}) do
            if not byZone[p.m] then
                byZone[p.m] = {}
                zones[#zones + 1] = p.m
            end
            byZone[p.m][id] = true
        end
    end
    local pointed = ns.QuestMap.Highlighted()
    if P:Shown() then
        Add(ns.QuestPanel.Details() or ns.QuestMap.Tracked())
        Add(hovered or pointed)
    end
    for i = 1, math.max(#zones, #areas) do
        local f = areas[i] or NewArea()
        if not f then break end
        if zones[i] then
            local l, r, t, b = Geo.Rect(zones[i])
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", ns.Map.Canvas(), "TOPLEFT", l * Geo.W, -t * Geo.H)
            f:SetSize((r - l) * Geo.W, (b - t) * Geo.H)
            f:SetMapID(zones[i])
            f.quests = byZone[zones[i]]
            f:Show()
            Draw(f)
        elseif f:IsShown() then
            f:DrawNone()
            f:Hide()
        end
    end
    for _, pin in ipairs(P.active) do
        pin:SetAlpha(ns.Opt("gameQuests") and pointed and pin.questID ~= pointed and DIM or 1)
    end
end
ns.QuestAreas = function() if ns.Map.IsShown() then QuestAreas() end end   -- (QuestMap.lua: a quest pointed at in the log)

function P:OnLayout()   -- (the map zoomed)
    for _, f in ipairs(areas) do if f:IsShown() then Draw(f) end end
end
function P:OnHidden() QuestAreas() end
function P:OnEnter(pin) hovered = pin.questID ns.QuestAreas() end
function P:OnLeave() hovered = nil ns.QuestAreas() end

function P:Tooltip(pin, tip)
    local id = pin.questID
    tip:SetText(C_QuestLog.GetTitleForQuestID(id) or ("#" .. id), 1, 0.82, 0, 1, true)
    if C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) then
        tip:AddLine(L.QUEST_DONE, 0.4, 1, 0.4)
    else
        for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
            if o.text and o.text ~= "" then
                if o.finished then tip:AddLine(o.text, 0.5, 0.5, 0.5, true) else tip:AddLine(o.text, 1, 1, 1, true) end
            end
        end
    end
    tip:AddLine(ns.Opt("gameQuests") and L.QUEST_HINT_TRACK or L.QUEST_HINT, 0.6, 0.6, 0.6, true)
end

function P:OnClick(pin, button)
    if button == "LeftButton" and IsControlKeyDown() then
        ns.Waypoints.Add(pin.mapID, pin.x, pin.y, C_QuestLog.GetTitleForQuestID(pin.questID), { navigate = true, temp = true })
    elseif button == "LeftButton" then
        ns.QuestMap.Click(pin.questID)
    end
end

local refresh = ns.Debounce(0.5, function() P:Update() end)
local function Changed()
    places = nil
    refresh()
end
ns.On("QUEST_LOG_UPDATE", Changed)
ns.On("QUEST_POI_UPDATE", Changed)
ns.On("QUEST_WATCH_UPDATE", refresh)
ns.On("ZMAP_OPTION", function(key) if key == "trackedOnly" or key == "gameQuests" then P:Update() end end)
ns.On("ZMAP_QUESTS", function() if ns.Opt("gameQuests") then P:Update() end end)   -- (the log's order: its colours)
ns.On("ZMAP_PANELS", ns.QuestAreas)   -- (a quest's details opened or closed)
ns.On("SUPER_TRACKING_CHANGED", function() if ns.Opt("gameQuests") then P:Update() end end)
