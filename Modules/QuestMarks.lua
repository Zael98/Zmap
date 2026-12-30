-- The quests of the data on the map (QuestMap.lua works out which marks there are): who gives those you can take, and
-- for those you carry their objectives, as areas or as dots, or who takes them.
local _, ns = ...
local L, Geo, Log = ns.L, ns.Geo, ns.QuestLog
local QM = ns.QuestMap

local QUESTS = ns.QUESTS or {}

local function InBox(m, u0, v0, u1, v1) return m.u > u0 and m.u < u1 and m.v > v0 and m.v < v1 end

local function QuestLine(id)
    local q = QUESTS[id]
    local r, g, b = ns.LevelColor(q[2] > 0 and q[2] or ns.You.Level())
    return ("[%d] %s"):format(q[2], QM.Title(id)), r, g, b
end

--------------------------------------------------------------------------------------------------------------
-- Who gives the quests you can take
--------------------------------------------------------------------------------------------------------------

local givers = ns.Pins.New("givers", { land = true, level = 48, size = 20, option = "available", options = { "trivial" }, minZoom = 3,
    cull = true })

function givers:Refresh()
    self:ReleaseAll()
    local showTrivial = ns.Opt("trivial")
    local u0, v0, u1, v1 = ns.Pins.ViewBox()
    for _, mark in ipairs(QM.Givers()) do
        if (showTrivial or not mark.trivial) and InBox(mark, u0, v0, u1, v1) then
            local pin = self:Acquire()
            pin.icon:SetAtlas(mark.trivial and "TrivialQuests" or "QuestNormal")
            pin.mark = mark
            self:Place(pin, mark.u, mark.v)
        end
    end
end

-- What a quest asks, its levels and who takes it, under its line in a tooltip (with Shift, as Questie shows them):
-- the game's own text for a quest of your log (in your language), else the data's (Questie's, in English)
local function LogText(id)
    if not QM.inLog[id] then return end
    local text = Log.WhileSelected(id, function() return (select(2, GetQuestLogQuestText())) end)
    if type(text) == "string" and text ~= "" then return text end
end
local function Details(tip, id)
    local q = QUESTS[id]
    if not q then return end
    ns.Hint(tip, L.QUEST_DETAIL_LEVELS:format(q[2], q[3], id))
    local text = LogText(id) or ns.QUEST_TEXT and ns.QUEST_TEXT[id] or q[22] ~= "" and q[22]
    if text then tip:AddLine(text, 1, 1, 1, true) end
    local t = QM.TurnIn(id)
    if t then tip:AddLine(L.TURN_IN:format(("%s (%s)"):format(t.name, Geo.Name(t.m))), 0.4, 1, 0.4, true) end
end

function givers:Tooltip(pin, tip)
    local mark = pin.mark
    local shift = IsShiftKeyDown()
    tip:SetText(QM.WhoName(mark), 1, 1, 1)
    tip:AddLine(L.QUESTS_HERE, 0.7, 0.7, 0.7)
    for _, id in ipairs(mark.quests) do
        tip:AddLine(QuestLine(id))
        if shift then Details(tip, id) end
    end
    ns.Hint(tip, Geo.Where(mark.m, mark.x, mark.y))
    ns.Hint(tip, L.CLICK_NAVIGATE)
    if not shift then ns.Hint(tip, L.QUEST_SHIFT_DETAILS) end
end

function givers:OnClick(pin, button)
    if button == "LeftButton" then QM.Navigate(pin.mark) end
end

--------------------------------------------------------------------------------------------------------------
-- The quests you carry
--------------------------------------------------------------------------------------------------------------

-- "Zmap: objectives", as areas (each group of its mobs and objects outlined, with a mark in its middle) or as dots (one
-- for each of them); with both, who takes a quest that is done, what is bought and where to get to.
local objectives = ns.Pins.New("objectives", { level = 47, size = 14, minZoom = 3, cull = true,
    options = { "dataMarks", "dataGaps", "trackedOnly", "quests" } })
local BUY_ICON = "Interface\\Icons\\INV_Misc_Coin_01"
local DIM = 0.25   -- (the other quests, while one stands out)

function objectives:Shown()
    return ns.Opt("dataMarks") ~= "off" and ns.Map.Zoom() >= self.minZoom
end

-- one quest of your log stands out on the map (its marks and areas; the others dim), nil: none
local highlight
function QM.Highlight(id)
    if highlight == id then return end
    highlight = id
    objectives:Update()
    ns.QuestPointed()
end
function QM.Highlighted() return highlight end

function objectives:Refresh()
    self:ReleaseAll()
    QM.ClearAreas()
    local u0, v0, u1, v1 = ns.Pins.ViewBox()
    local areas = ns.Opt("dataMarks") == "areas"
    local hi = highlight
    local function Fade(quest) return hi and quest ~= hi and DIM or 1 end
    local function Grow(quest) return hi and quest == hi and 1.4 or 1 end
    if areas then
        for _, a in ipairs(QM.Areas()) do
            if a.u1 > u0 and a.u0 < u1 and a.v1 > v0 and a.v0 < v1 and QM.Drawn(a.mark) then
                QM.DrawArea(a, Fade(a.mark.quest))
                local pin = self:Acquire()
                pin.icon:SetAtlas("WhiteCircle-RaidBlips")
                pin.icon:SetVertexColor(a.color[1], a.color[2], a.color[3])
                pin:SetAlpha(Fade(a.mark.quest))
                pin.mark = a.mark
                self:Place(pin, a.u, a.v, 1.4 * Grow(a.mark.quest))
            end
        end
    end
    for _, mark in ipairs(QM.Objectives()) do
        if InBox(mark, u0, v0, u1, v1) and (not areas or mark.turnIn or mark.buy or mark.reach) and QM.Drawn(mark) then
            local pin = self:Acquire()
            local grow = Grow(mark.quest)
            pin:SetAlpha(Fade(mark.quest))
            if mark.turnIn then
                pin.icon:SetAtlas("QuestTurnin")
                pin.icon:SetVertexColor(1, 1, 1)
                self:Place(pin, mark.u, mark.v, 1.5 * grow)
            elseif mark.buy then
                pin.icon:SetTexture(BUY_ICON)
                pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                pin.icon:SetVertexColor(1, 1, 1)
                self:Place(pin, mark.u, mark.v, 1.3 * grow)
            elseif mark.reach then
                pin.icon:SetAtlas("Waypoint-MapPin-Untracked")
                pin.icon:SetVertexColor(mark.color[1], mark.color[2], mark.color[3])
                self:Place(pin, mark.u, mark.v, 1.8 * grow)
            else
                pin.icon:SetAtlas("WhiteCircle-RaidBlips")
                pin.icon:SetVertexColor(mark.color[1], mark.color[2], mark.color[3])
                self:Place(pin, mark.u, mark.v, grow)
            end
            pin.mark = mark
        end
    end
end

function objectives:OnHidden() QM.ClearAreas() end

function objectives:Tooltip(pin, tip)
    local mark = pin.mark
    tip:SetText(QM.WhoName(mark), 1, 1, 1)
    if mark.turnIn then
        tip:AddLine(L.TURN_IN:format(QM.Title(mark.quest)), 0.4, 1, 0.4, true)
    else
        if mark.buy then tip:AddLine(L.QUEST_BUY, 1, 0.82, 0) end
        if mark.reach then tip:AddLine(L.QUEST_REACH, 1, 0.82, 0) else tip:AddLine(QuestLine(mark.quest)) end
        Log.AddObjectives(tip, mark.quest)
    end
    if IsShiftKeyDown() then Details(tip, mark.quest) else ns.Hint(tip, L.QUEST_SHIFT_DETAILS) end
    ns.Hint(tip, QM.ClickHint())
end

-- a quest of your log: its details in Zmap's quest log (QM.Click); with Ctrl, the arrow there
function objectives:OnClick(pin, button)
    if button ~= "LeftButton" then return end
    if IsControlKeyDown() then QM.Navigate(pin.mark) else QM.Click(pin.mark.quest) end
end

--------------------------------------------------------------------------------------------------------------
-- As things change
--------------------------------------------------------------------------------------------------------------

function QM.GiversChanged()
    QM.Outdate()
    givers:Update()
end

local function Changed()
    QM.Outdate()
    givers:Update()
    objectives:Update()
    ns.Fire("ZMAP_QUESTS")   -- (the quests panel)
end
local later = ns.Debounce(0.5, Changed)
ns.On("QUEST_LOG_UPDATE", later)
ns.On("QUEST_TURNED_IN", later)
ns.On("QUEST_ACCEPTED", later)
ns.On("QUEST_REMOVED", later)
ns.On("PLAYER_LEVEL_UP", later)
ns.On("UPDATE_FACTION", later)   -- (quests that need a standing, a profession or a spell)
ns.On("SKILL_LINES_CHANGED", later)
ns.On("SPELLS_CHANGED", later)
ns.On("ZMAP_OPTION", function(key)
    if key == "repeatable" or key == "questContent" then QM.GiversChanged() end
end)
ns.On("QUEST_POI_UPDATE", ns.Debounce(0.5, function() objectives:Update() end))   -- (the game learned where a quest is)
ns.On("ZMAP_SHOW", QM.Outdate)
-- tracking a quest or not: only what is shown changes
local tracking = ns.Debounce(0.2, function()
    QM.ReadTracked()
    if not ns.Opt("trackedOnly") then return end
    objectives:Update()
    ns.Fire("ZMAP_TRACKING")   -- (the game's marks and areas: Quests.lua)
end)
ns.On("QUEST_WATCH_UPDATE", tracking)
ns.On("QUEST_WATCH_LIST_CHANGED", tracking)
ns.On("SUPER_TRACKING_CHANGED", tracking)
