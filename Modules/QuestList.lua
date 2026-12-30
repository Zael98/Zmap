-- The quest log's list: your quests under their zone (or by level, or nearest first), those the search finds, each with
-- its icon, level, tags, who of your group has it too, a box to track it and what is left of it; its bar and its menus.
local _, ns = ...
local L, Geo, Log, Rows, G = ns.L, ns.Geo, ns.QuestLog, ns.QuestRows, ns.GameText
local List = {}
ns.QuestList = List

local WIDTH, PAD = Rows.WIDTH, Rows.PAD
local SORTS = { "zone", "level", "near" }
local SORT_NAMES = { zone = L.QUEST_SORT_ZONE, level = L.QUEST_SORT_LEVEL, near = L.QUEST_SORT_NEAR }
local bar   -- the search box, the order, folding every zone

local function SortMode() return ns.db.questSort or "zone" end

--------------------------------------------------------------------------------------------------------------
-- What it says of a quest, which ones it finds
--------------------------------------------------------------------------------------------------------------

local function MaxQuests()
    local max = C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept()
    return (type(max) == "number" and max > 0) and max or (type(MAX_QUESTS) == "number" and MAX_QUESTS) or 25
end

-- who of your group has it too
local function Mates(id)
    local n = #ns.QuestGroup.For(id)
    return n > 0 and (" |cff66ccff[+" .. n .. "]|r") or ""
end

-- yards to its next mark (nil: not on your continent, or nowhere known)
-- (each quest's nearest mark is worked out again only once you have moved 20 yards, or the quests changed: finding
-- it walks the marks, and asks the game zone by zone for those it lacks)
local nearCache, nearAt = {}, nil
local function NearestMark(id)
    local px, py = Geo.PlayerYards()
    if not px or not nearAt or (px - nearAt[1]) ^ 2 + (py - nearAt[2]) ^ 2 > 400 then
        wipe(nearCache)
        nearAt = px and { px, py } or nil
    end
    local mark = nearCache[id]
    if mark == nil then
        mark = ns.QuestMap.Next(id) or false
        nearCache[id] = mark
    end
    return mark or nil
end
ns.On("ZMAP_QUESTS", function() wipe(nearCache) end)

local function Yards(id)
    local mark = NearestMark(id)
    local u, v, m = Geo.UnitPosition("player")
    if not (mark and u and mark.m) or Geo.Instance(m) ~= Geo.Instance(mark.m) then return end
    return Geo.Yards(Geo.Instance(m), u, v, mark.u, mark.v)
end

local function Matches(e, query)
    if query == "" then return true end
    if ns.QuestMap.Title(e.id):lower():find(query, 1, true) then return true end
    for _, o in ipairs(Log.Objectives(e.id)) do
        if o.text:lower():find(query, 1, true) then return true end
    end
    return false
end

local function Query()
    local text = bar and bar.search:GetText() or ""
    return (text:gsub("^%s+", ""):gsub("%s+$", "")):lower()
end

--------------------------------------------------------------------------------------------------------------
-- Its menus
--------------------------------------------------------------------------------------------------------------

-- right-click on a quest of the list
function List.Menu(owner, id)
    ns.ContextMenu(owner, function(_, root)
        root:CreateTitle(ns.QuestMap.Title(id))
        root:CreateButton(L.QUEST_GO, function() ns.QuestMap.GoTo(id) end)
        if ns.QuestMap.TurnIn(id) then root:CreateButton(L.QUEST_GO_TURN_IN, function() ns.QuestMap.GoToTurnIn(id) end) end
        root:CreateButton(Log.IsWatched(id) and G("UNTRACK_QUEST", "Untrack Quest") or G("TRACK_QUEST", "Track Quest"),
            function() ns.QuestPanel.ToggleWatch(id) end)
        if GetQuestLink then root:CreateButton(L.QUEST_LINK, function() Log.Link(id) end) end
        root:CreateButton(L.QUEST_WOWHEAD, function() Log.CopyWowhead(id) end)
        local share = root:CreateButton(G("SHARE_QUEST", "Share Quest"), function() Log.Share(id) end)
        if not Log.CanShare(id) then share:SetEnabled(false) end
        root:CreateButton(G("ABANDON_QUEST_ABBREV", "Abandon"), function() Log.Abandon(id) end)
    end)
end

-- right-click on a zone: all its quests tracked or untracked
local function WatchAll(quests, on)
    Log.WatchAll(quests, on)
    ns.QuestPanel.Refresh()
end
local function HeaderMenu(owner, title, quests)
    ns.ContextMenu(owner, function(_, root)
        root:CreateTitle(title)
        root:CreateButton(L.QUEST_TRACK_ZONE, function() WatchAll(quests, true) end)
        root:CreateButton(L.QUEST_UNTRACK_ZONE, function() WatchAll(quests, false) end)
    end)
end

--------------------------------------------------------------------------------------------------------------
-- Its rows
--------------------------------------------------------------------------------------------------------------

-- a zone's header, as the layers panel's: its name in gold, a line under it, the + / - that folds its quests
-- (Zmap's own: Blizzard's log keeps listing a folded header's quests); right-click: track or untrack them all
local function HeaderRow(page)
    local b = CreateFrame("Button", nil, page)
    b:SetHeight(20)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("LEFT", 6, 1)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetPoint("BOTTOMLEFT", 4, 0)
    b.line:SetPoint("BOTTOMRIGHT", -4, 0)
    b.line:SetHeight(1)
    b.line:SetColorTexture(0.62, 0.55, 0.38, 0.45)
    b.fold = b:CreateTexture(nil, "OVERLAY")
    b.fold:SetSize(14, 14)
    b.fold:SetPoint("RIGHT", -6, 1)
    ns.Lights(b)
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" then return HeaderMenu(self, self.title, self.quests) end
        ns.db.questFolded = ns.db.questFolded or {}
        ns.db.questFolded[self.title] = not ns.db.questFolded[self.title] or nil
        ns.QuestPanel.Refresh()
    end)
    return b
end

local function QuestRow(page)
    local b = CreateFrame("Button", nil, page)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.stripe = b:CreateTexture(nil, "ARTWORK")
    b.stripe:SetPoint("TOPLEFT", 0, -2)
    b.stripe:SetSize(3, 16)
    b.poi = b:CreateTexture(nil, "ARTWORK")
    b.poi:SetPoint("TOPLEFT", 6, 0)
    b.poi:SetSize(20, 20)
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetPoint("CENTER", b.poi, "CENTER")
    b.icon:SetSize(14, 14)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("TOPLEFT", 30, -3)
    b.text:SetWidth(WIDTH - 2 * PAD - 54)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(true)
    b.check = CreateFrame("Button", nil, b)
    b.check:SetSize(18, 18)
    b.check:SetPoint("TOPRIGHT", -2, -1)
    b.check.box = b.check:CreateTexture(nil, "ARTWORK")
    b.check.box:SetAllPoints()
    b.check.box:SetAtlas("checkbox-minimal")
    b.check.mark = b.check:CreateTexture(nil, "OVERLAY")
    b.check.mark:SetAllPoints()
    b.check.mark:SetAtlas("checkmark-minimal")
    b.check:SetScript("OnClick", function(self) ns.QuestPanel.ToggleWatch(self:GetParent().quest) end)
    ns.Lights(b)
    b:SetScript("OnClick", function(self, button)
        if button == "LeftButton" and IsShiftKeyDown() and Log.Link(self.quest) then return end
        if button == "RightButton" then List.Menu(self, self.quest) else ns.QuestPanel.Show(self.quest) end
    end)
    -- its marks stand out on the map while the mouse is on it
    b:SetScript("OnEnter", function(self) ns.QuestMap.Highlight(self.quest) end)
    b:SetScript("OnLeave", function() ns.QuestMap.Highlight(nil) end)
    return b
end

-- the quest's icon: ready to turn in, or in progress (Blizzard's own); golden for the one the game tracks
local function SetIcon(row, id)
    local gold = ns.QuestMap.Tracked() == id
    if C_QuestLog.IsComplete(id) then
        if gold then row.poi:SetAtlas("UI-QuestPoi-QuestNumber-SuperTracked") else row.poi:SetTexture(nil) end
        row.icon:SetAtlas("UI-QuestIcon-TurnIn-Normal")
        row.icon:SetSize(20, 20)
    else
        row.poi:SetAtlas(gold and "UI-QuestPoi-QuestNumber-SuperTracked" or "UI-QuestPoi-QuestNumber")
        row.icon:SetAtlas(gold and "Quest-In-Progress-Icon-Brown" or "Quest-In-Progress-Icon-yellow")
        row.icon:SetSize(14, 14)
    end
end

local function Quest(y, e, mode)
    local id, info = e.id, e.info
    local q = Rows.Take("quest", QuestRow, y, PAD - 4, PAD)
    q.quest = id
    local away = mode == "near" and e.yards and (" |cff999999" .. L.YARDS:format(math.floor(e.yards + 0.5)) .. "|r") or ""
    local line, c = Log.Line(id, info)
    q.text:SetText(line .. Mates(id) .. away)
    q.text:SetTextColor(c[1], c[2], c[3])
    SetIcon(q, id)
    local color = ns.QuestMap.Color(id)
    q.stripe:SetColorTexture(color and color[1] or 0.5, color and color[2] or 0.5, color and color[3] or 0.5, color and 1 or 0)
    q.check.mark:SetShown(Log.IsWatched(id))
    local h = math.max(20, Rows.Height(q.text) + 6)
    q:SetHeight(h)
    y = y + h
    -- what is left of it
    if C_QuestLog.IsComplete(id) then
        y = Rows.Text(y, "- " .. G("QUEST_WATCH_QUEST_READY", L.QUEST_READY), "GameFontHighlightSmall", { 0.4, 1, 0.4 }, 26)
    else
        for _, o in ipairs(Log.Objectives(id)) do
            if not o.finished then y = Rows.Text(y, "- " .. o.text, "GameFontHighlightSmall", { 0.85, 0.85, 0.85 }, 26, 2) end
        end
    end
    return y + 6
end

--------------------------------------------------------------------------------------------------------------
-- The list
--------------------------------------------------------------------------------------------------------------

-- laid out in the order chosen; how high it is, and the panel's title: how full the log is
function List.Draw()
    local y = 4
    local query, mode = Query(), SortMode()
    local entries = Log.Entries()
    local shown = {}
    for _, e in ipairs(entries) do
        if Matches(e, query) then shown[#shown + 1] = e end
    end
    if mode == "level" then
        for _, e in ipairs(shown) do e.level = Log.Level(e.id, e.info) or 0 end
        table.sort(shown, function(a, b)
            if a.level ~= b.level then return a.level < b.level end
            return ns.QuestMap.Title(a.id) < ns.QuestMap.Title(b.id)
        end)
    elseif mode == "near" then
        for _, e in ipairs(shown) do e.yards = Yards(e.id) end
        table.sort(shown, function(a, b)
            if (a.yards ~= nil) ~= (b.yards ~= nil) then return a.yards ~= nil end
            if a.yards and a.yards ~= b.yards then return a.yards < b.yards end
            return ns.QuestMap.Title(a.id) < ns.QuestMap.Title(b.id)
        end)
    end
    local foldedSet = ns.db.questFolded or {}
    local header, folded
    for _, e in ipairs(shown) do
        if mode == "zone" and e.header ~= (header and header.title) then
            header = Rows.Take("header", HeaderRow, y, 2, 2)
            header.title, header.quests = e.header, {}
            header.text:SetText(e.header)
            folded = foldedSet[e.header] == true and query == ""   -- (a search shows what it finds)
            ns.FoldMark(header.fold, not folded)
            y = y + 24
        end
        if header then table.insert(header.quests, e.id) end
        if not (mode == "zone" and folded) then y = Quest(y, e, mode) end
    end
    if #shown == 0 then y = Rows.Text(y, #entries == 0 and L.QUEST_PANEL_EMPTY or L.QUEST_NO_MATCH, "GameFontDisable") end
    -- how full the log is: orange near the limit, red at it
    local count, max = #entries, MaxQuests()
    local color = count >= max and "ff4040" or count >= max - 2 and "ff9933" or "ffd100"
    return y, ("|cff%s%s|r"):format(color, L.QUEST_PANEL_COUNT:format(count, max))
end

--------------------------------------------------------------------------------------------------------------
-- Its bar
--------------------------------------------------------------------------------------------------------------

-- every zone folded, or (all folded already) every zone open
function List.FoldAll()
    ns.db.questFolded = ns.db.questFolded or {}
    local zones, open = {}, false
    for _, e in ipairs(Log.Entries()) do
        if not zones[e.header] then
            zones[e.header] = true
            if not ns.db.questFolded[e.header] then open = true end
        end
    end
    for zone in pairs(zones) do ns.db.questFolded[zone] = open or nil end
    ns.QuestPanel.Refresh()
end

-- by zone, by level, nearest first (the next one)
function List.CycleSort()
    ns.db.questSort = ns.NextOf(SORTS, SortMode())
    ns.QuestPanel.ToTop()
end

function List.CreateBar(panel)
    bar = CreateFrame("Frame", nil, panel)
    bar:SetPoint("TOPLEFT", 8, -28)
    bar:SetPoint("TOPRIGHT", -8, -28)
    bar:SetHeight(22)
    bar.search = CreateFrame("EditBox", nil, bar, "SearchBoxTemplate")
    bar.search:SetSize(150, 20)
    bar.search:SetPoint("LEFT", 4, 0)
    bar.search:SetAutoFocus(false)
    if bar.search.Instructions then bar.search.Instructions:SetText(L.QUEST_SEARCH) end
    bar.search:HookScript("OnTextChanged", function() ns.QuestPanel.ToTop() end)
    bar.fold = ns.Button(bar, "+/-", 30, List.FoldAll, L.QUEST_FOLD_ALL)
    bar.fold:SetPoint("RIGHT", 0, 0)
    bar.sort = ns.Button(bar, SORT_NAMES[SortMode()], 76, List.CycleSort, L.QUEST_SORT_TIP)
    bar.sort:SetPoint("RIGHT", bar.fold, "LEFT", -4, 0)
end

-- (the details have no use for it)
function List.ShowBar(shown)
    bar:SetShown(shown)
    bar.sort:SetText(SORT_NAMES[SortMode()])
end

-- the search box's text (for the tests)
function List.Search(text)
    if bar then bar.search:SetText(text or "") end
end
