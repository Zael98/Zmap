-- Your quest log, for the modules that show its quests (on its panel, the map, the minimap, NPCs, your group's): which
-- are in it, how each one's line reads, what is left of it; tracking, sharing, abandoning and linking them.
local _, ns = ...
local L = ns.L
local Log = {}
ns.QuestLog = Log

local QUESTS = ns.QUESTS
local GOLD = { 1, 0.82, 0 }

--------------------------------------------------------------------------------------------------------------
-- What is in it
--------------------------------------------------------------------------------------------------------------

-- its quests' IDs, in its order
function Log.IDs()
    local ids = {}
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID and info.questID > 0 then ids[#ids + 1] = info.questID end
    end
    return ids
end

-- the same as the game shows them (some it hides), under their zones: { { id, info (Info), header }, ... }
function Log.Entries()
    local out, header = {}, ""
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and info.isHeader then
            header = info.title or ""
        elseif info and info.questID and info.questID > 0 and not info.isHidden then
            out[#out + 1] = { id = info.questID, info = info, header = header }
        end
    end
    return out
end

function Log.Has(id) return C_QuestLog.GetLogIndexForQuestID(id) ~= nil end

-- what it says of a quest (C_QuestLog.GetInfo); nil: not in it
function Log.Info(id)
    local index = C_QuestLog.GetLogIndexForQuestID(id)
    return index and C_QuestLog.GetInfo(index)
end

-- a quest's objectives, those with a text (it can take the game a while to have it): { { text, finished, ... }, ... }
function Log.Objectives(id)
    local out = {}
    for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
        if o.text and o.text ~= "" then out[#out + 1] = o end
    end
    return out
end

-- What the game tells, or does, only for the quest selected in it: fn(), with this one selected meanwhile
function Log.WhileSelected(id, fn)
    local before = C_QuestLog.GetSelectedQuest()
    C_QuestLog.SetSelectedQuest(id)
    local result = fn()
    if before and before ~= 0 then C_QuestLog.SetSelectedQuest(before) end
    return result
end

--------------------------------------------------------------------------------------------------------------
-- How a quest reads (info: what the log says of it, when it is at hand)
--------------------------------------------------------------------------------------------------------------

-- its level: the log's, else the data's (nil: not known)
function Log.Level(id, info)
    info = info or Log.Info(id)
    local level = info and info.level
    if not level or level == 0 then level = QUESTS[id] and QUESTS[id][2] end
    return level and level > 0 and level or nil
end

-- the colour of how hard it is for you (grey, green, yellow, orange, red), as the map's levels: { r, g, b }
function Log.Color(id, info)
    local level = Log.Level(id, info)
    return level and { ns.LevelColor(level) } or GOLD
end

-- its tags in the game's words: elite, group, dungeon, raid...
local function Tags(id, info)
    local tag = C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(id)
    local name = tag and tag.tagName ~= "" and tag.tagName
    if not name and info and info.suggestedGroup and info.suggestedGroup > 1 then
        name = L.QUEST_GROUP_TAG:format(info.suggestedGroup)
    end
    return name and (" |cff9fd0ff(" .. name .. ")|r") or ""
end

-- its line, "[24] The Defias Brotherhood (Elite)", and that colour
function Log.Line(id, info)
    info = info or Log.Info(id)
    local level = Log.Level(id, info)
    return (level and ("[" .. level .. "] ") or "") .. ns.QuestMap.Title(id) .. Tags(id, info), Log.Color(id, info)
end

-- its objectives in a tooltip, those done in grey
function Log.AddObjectives(tip, id)
    for _, o in ipairs(Log.Objectives(id)) do
        local c = o.finished and 0.5 or 1
        tip:AddLine(o.text, c, c, c, true)
    end
end

--------------------------------------------------------------------------------------------------------------
-- Tracking
--------------------------------------------------------------------------------------------------------------

function Log.IsWatched(id) return C_QuestLog.GetQuestWatchType(id) ~= nil end

-- Tracks a quest. The game tracks 25 at most and does nothing, without a word, when there are as many: then its own
-- message about it, and false.
function Log.Watch(id)
    local max = Constants and Constants.QuestWatchConsts and Constants.QuestWatchConsts.MAX_QUEST_WATCHES
    if max and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetNumQuestWatches() >= max then
        UIErrorsFrame:AddMessage(OBJECTIVES_WATCH_TOO_MANY or "", 1, 0.1, 0.1)
        return false
    end
    C_QuestLog.AddQuestWatch(id)
    return true
end

function Log.ToggleWatch(id)
    if Log.IsWatched(id) then C_QuestLog.RemoveQuestWatch(id) else Log.Watch(id) end
end

-- several quests tracked, or untracked
function Log.WatchAll(quests, on)
    for _, id in ipairs(quests) do
        local watched = Log.IsWatched(id)
        if on and not watched and not Log.Watch(id) then break end
        if not on and watched then C_QuestLog.RemoveQuestWatch(id) end
    end
end

-- By itself (options): a quest you take is tracked; one whose objectives are done is no longer
ns.On("QUEST_ACCEPTED", function(a, b)
    local id = b or a   -- (Blizzard's mainline: the quest; classic clients: its log index, then the quest)
    if ns.Opt("autoTrack") and type(id) == "number" and C_QuestLog.AddQuestWatch then C_QuestLog.AddQuestWatch(id) end
end)

local wasDone   -- the quests ready to turn in last time (nil: not looked yet, nothing untracked the first time)
local function Untrack()
    local now = {}
    for _, e in ipairs(Log.Entries()) do
        if C_QuestLog.IsComplete(e.id) then now[e.id] = true end
    end
    if wasDone and ns.Opt("autoUntrack") then
        for id in pairs(now) do
            if not wasDone[id] and Log.IsWatched(id) then C_QuestLog.RemoveQuestWatch(id) end
        end
    end
    wasDone = now
end
ns.On("QUEST_LOG_UPDATE", ns.Debounce(0.3, Untrack))

--------------------------------------------------------------------------------------------------------------
-- Sharing, abandoning, linking
--------------------------------------------------------------------------------------------------------------

-- whether a quest can be shared now, by Blizzard's own rule (its quest log): the quest can be shared, you are in a
-- group, and it is not disabled for this session
function Log.CanShare(id)
    if not IsInGroup() then return false end
    if C_QuestLog.IsQuestDisabledForSession and C_QuestLog.IsQuestDisabledForSession(id) then return false end
    return not C_QuestLog.IsPushableQuest or C_QuestLog.IsPushableQuest(id) == true
end

-- shared with your group, abandoned: as Blizzard's quest log does it (its own confirmation)
function Log.Share(id)
    if not Log.CanShare(id) then return end
    if QuestMapQuestOptions_ShareQuest then
        QuestMapQuestOptions_ShareQuest(id)
    else
        QuestLogPushQuest(C_QuestLog.GetLogIndexForQuestID(id))
    end
end

function Log.Abandon(id)
    if QuestMapQuestOptions_AbandonQuest then
        QuestMapQuestOptions_AbandonQuest(id)
        return
    end
    Log.WhileSelected(id, function()
        C_QuestLog.SetAbandonQuest()
        StaticPopup_Show("ABANDON_QUEST", ns.QuestMap.Title(id))
    end)
end

-- its link into the chat; false: the game has none
function Log.Link(id)
    local link = GetQuestLink and GetQuestLink(id)
    if not link then return false end
    ns.InsertInChat(link)
    return true
end

-- a quest's page on Wowhead (Forever's database, in your language): an addon cannot open a browser, so the address
-- waits in a box to copy
local WOWHEAD_LANG = { deDE = "de/", esES = "es/", esMX = "es/", frFR = "fr/", itIT = "it/", ptBR = "pt/", ruRU = "ru/",
    koKR = "ko/", zhCN = "cn/", zhTW = "tw/" }
local function WowheadURL(id)
    return ("https://www.wowhead.com/%sforever/quest=%d"):format(WOWHEAD_LANG[GetLocale()] or "", id)
end

function Log.CopyWowhead(id)
    if not StaticPopupDialogs then return end
    StaticPopupDialogs.ZMAP_COPY_URL = StaticPopupDialogs.ZMAP_COPY_URL or {
        text = "%s", button1 = CLOSE or "Close", hasEditBox = true, editBoxWidth = 320,
        timeout = 0, whileDead = true, hideOnEscape = true,
        OnShow = function(self, data)
            local edit = self.editBox or (self.GetEditBox and self:GetEditBox())
            if edit then
                edit:SetText(data)
                edit:HighlightText()
                edit:SetFocus()
            end
        end,
        EditBoxOnEscapePressed = function(edit) edit:GetParent():Hide() end,
        EditBoxOnEnterPressed = function(edit) edit:GetParent():Hide() end,
    }
    StaticPopup_Show("ZMAP_COPY_URL", L.COPY_URL, nil, WowheadURL(id))
end
