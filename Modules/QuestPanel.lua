-- Your quest log on the map's side, as Blizzard's map has it: the quests under their zone (the headers fold; a
-- right-click on one tracks or untracks all its quests), each with its icon (in progress, or ready to turn in),
-- its level in the colour of how hard it is for you, its tags (elite, group, dungeon), who of your group has it
-- too, its colour on Zmap's map, a box to track it and what is left of it. On top: how full the log is, a search
-- box, the order (by zone, by level, nearest first) and folding every zone at once. Hovering a quest makes its
-- marks stand out on the map; Shift-click links it in the chat. A click shows its details (what it is about,
-- what it asks, who takes it, your group's progress, its rewards with their tooltips) with Back, Go there,
-- Track, Share and Abandon; so does a click on its marks on the map. The top bar's Quests button shows and hides
-- it; the wheel scrolls it. Its size, side, background and the automatic tracking are options.
-- Here the panel itself: QuestList.lua writes the list, QuestDetails.lua the details; QuestLog.lua reads the game's log.
local _, ns = ...
local L, Log, Rows, List, Details = ns.L, ns.QuestLog, ns.QuestRows, ns.QuestList, ns.QuestDetails
local QP = {}
ns.QuestPanel = QP

local WIDTH, TOP, BOTTOM = Rows.WIDTH, 58, 34
QP.WIDTH = WIDTH
local panel, view, content
local scroll = 0      -- pixels scrolled
local shownQuest      -- the quest whose details are shown (nil: the list)

-- the list where the wheel left it (scrolling only moves it: it is not built again)
local function Scroll()
    local room = view:GetHeight() or 0
    scroll = math.max(0, math.min(scroll, (content:GetHeight() or 0) - room))
    content:ClearAllPoints()
    content:SetPoint("TOPLEFT", view, "TOPLEFT", 0, scroll)
    content:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, scroll)
end

local function Paint()
    if not (panel and panel:IsShown()) then return end
    Rows.ReleaseAll()
    if shownQuest and not Log.Has(shownQuest) then shownQuest = nil end   -- (no longer in the log)
    local height, title
    if shownQuest then height, title = Details.Draw(shownQuest) else height, title = List.Draw() end
    panel.title:SetText(title)
    Details.ShowButtons(shownQuest ~= nil)
    List.ShowBar(shownQuest == nil)
    view:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, shownQuest and -30 or -TOP)
    view:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -4, shownQuest and BOTTOM or 6)
    content:SetHeight(math.max(height, 1))
    Scroll()
end
QP.Refresh = Paint
function QP.ToTop()   -- (a list in another order, or with other quests)
    scroll = 0
    Paint()
end
function QP.Panel() return panel end   -- (for the tests)

-- where it goes: the map's right side, or its left one beside the layers panel; its background
local function Place()
    if not panel then return end
    local frame = ns.Map.Frame()
    local s = ns.Opt("questScale")
    panel:ClearAllPoints()
    panel.tab:ClearAllPoints()
    if ns.Opt("questSide") == "left" then
        local layers = frame.layersPanel
        local open = layers and layers:IsShown()
        local x = open and (layers:GetWidth() + 12) or 6
        panel:SetPoint("TOPLEFT", frame.viewport, "TOPLEFT", x / s, -6 / s)
        panel:SetPoint("BOTTOMLEFT", frame.viewport, "BOTTOMLEFT", x / s, 6 / s)
        panel.tab:SetPoint("TOPLEFT", frame.viewport, "TOPLEFT", (open and x or 96) / s, -6 / s)
    else
        panel:SetPoint("TOPRIGHT", frame.viewport, "TOPRIGHT", -6 / s, -6 / s)
        panel:SetPoint("BOTTOMRIGHT", frame.viewport, "BOTTOMRIGHT", -6 / s, 6 / s)
        panel.tab:SetPoint("TOPRIGHT", frame.viewport, "TOPRIGHT", -6 / s, -6 / s)
    end
    local alpha = ns.Opt("questAlpha")
    panel:SetBackdropColor(0.05, 0.05, 0.06, alpha)
    panel.tab:SetBackdropColor(0.05, 0.05, 0.06, alpha)
end

local function Create()
    local frame = ns.Map.Frame()
    -- (folded away to a tab at the map's corner, as the layers panel)
    panel = ns.SidePanel(WIDTH, "Next", 92, L.OPT_QUESTS, function(open) QP.Toggle(open) end)
    panel.tab.icon:SetAtlas("QuestNormal")
    panel.tab:Hide()
    frame.questsPanel, frame.questsTab = panel, panel.tab
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(_, delta)
        scroll = scroll - delta * 40
        Scroll()
    end)
    List.CreateBar(panel)
    view = CreateFrame("Frame", nil, panel)
    view:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -TOP)
    view:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -4, 6)
    view:SetClipsChildren(true)
    content = CreateFrame("Frame", nil, view)
    content:SetPoint("TOPLEFT")
    content:SetPoint("TOPRIGHT")
    Rows.On(content)
    Details.CreateButtons(panel)
    panel:Hide()
    QP.ApplyScale()
end

-- its size (the option): the whole panel and its tab, text, icons and buttons alike
function QP.ApplyScale()
    if not panel then return end
    local s = ns.Opt("questScale")
    panel:SetScale(s)
    panel.tab:SetScale(s)
    Place()
    Paint()
end

-- how wide it is on the map's right side (the route panel goes on its left); 0 on the left side
function QP.Width()
    if ns.Opt("questSide") == "left" then return 0 end
    return WIDTH * ns.Opt("questScale")
end

ns.On("ZMAP_OPTION", function(key)
    if key == "questScale" or key == "questSide" then
        QP.ApplyScale()
        ns.Fire("ZMAP_PANELS")
    elseif key == "questAlpha" then
        Place()
    end
end)
-- (the layers panel opened or folded: on the left side, the log moves beside it)
ns.On("ZMAP_PANELS", function() if ns.Opt("questSide") == "left" then Place() end end)

-- shown or hidden (nil: the other way round); remembered
function QP.Toggle(show)
    if not ns.Map.Frame() then return end
    if not panel then Create() end
    if show == nil then show = not panel:IsShown() end
    ns.db.questPanel = show
    panel:SetShown(show)
    panel.tab:SetShown(not show)
    Paint()
    ns.Fire("ZMAP_PANELS")
end

function QP.Shown() return panel ~= nil and panel:IsShown() end
function QP.Details() return QP.Shown() and shownQuest or nil end   -- the quest whose details are open

-- a quest's details (nil: back to the list), the log opened; the map goes to where it is
function QP.Show(id)
    if not ns.Map.Frame() then return end
    shownQuest, scroll = id, 0
    QP.Toggle(true)
    if id then
        local mark = ns.QuestMap.Next(id)
        if mark then ns.Map.Show(mark.u, mark.v) end
    end
end

function QP.ToggleWatch(id)
    if not id then return end
    Log.ToggleWatch(id)
    Paint()
end

-- for the tests: the list's actions; the texts shown, whether it is open, the quest shown; its title
QP.Menu, QP.FoldAll, QP.CycleSort = List.Menu, List.FoldAll, List.CycleSort
function QP.Search(text)
    List.Search(text)
    QP.ToTop()
end
function QP.Lines()
    if not QP.Shown() then return {}, false end
    return Rows.Texts(), true, shownQuest
end
function QP.Title() return panel and panel.title:GetText() end

ns.On("ZMAP_QUESTS", Paint)   -- (the quest log changed: QuestMap.lua has taken it in; or your group's did)
ns.On("QUEST_WATCH_LIST_CHANGED", Paint)
ns.On("SUPER_TRACKING_CHANGED", Paint)
-- on the map from its opening (folded only if you fold it)
ns.On("ZMAP_SHOW", function() QP.Toggle(ns.db.questPanel ~= false) end)
