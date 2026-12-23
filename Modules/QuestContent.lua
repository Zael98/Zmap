-- Quests that nobody gives yet: those of raids and events Forever has not opened (Data/QuestContent.lua: Molten Core's
-- attunement, Ahn'Qiraj's war effort, the Scourge Invasion...). They are off the map, group by group, until you turn
-- a group on in the layers panel, or the game shows that it is open: a giver offers you one of its quests, or you
-- carry one.
local _, ns = ...
local L = ns.L
local QC = {}
ns.QuestContent = QC

local group = {}   -- [questID] = the group it belongs to
for _, g in ipairs(ns.QUEST_CONTENT) do
    for _, id in ipairs(g.quests) do group[id] = g end
end

function QC.Name(g) return g.names and ns.Name(g.names) or L["CONTENT_" .. g.key] end

-- the groups turned on, for all your characters: ns.db.questContent[key] = true
function QC.IsShown(key) return ns.db.questContent ~= nil and ns.db.questContent[key] == true end

function QC.SetShown(key, on)
    ns.db.questContent = ns.db.questContent or {}
    ns.db.questContent[key] = on or nil
    ns.Fire("ZMAP_OPTION", "questContent")
end

-- every group on (or off)
function QC.SetAllShown(on)
    ns.db.questContent = {}
    for _, g in ipairs(on and ns.QUEST_CONTENT or {}) do ns.db.questContent[g.key] = true end
    ns.Fire("ZMAP_OPTION", "questContent")
end

-- how many groups are on: all of them, some (true, false), none
function QC.Shown()
    local all, any = true, false
    for _, g in ipairs(ns.QUEST_CONTENT) do
        if QC.IsShown(g.key) then any = true else all = false end
    end
    return any, any and all
end

-- a quest of something that is not open, as far as Zmap knows
function QC.Hides(id) return group[id] ~= nil and not QC.IsShown(group[id].key) end

-- a quest that a giver offers you, or that you carry: what it belongs to is open
function QC.Found(id)
    if not QC.Hides(id) then return end
    QC.SetShown(group[id].key, true)
    ns.Print(L.CONTENT_FOUND:format(QC.Name(group[id])))
end

ns.On("ZMAP_QUESTS", function()   -- (your quest log changed)
    for i = 1, (C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0) do
        local info = C_QuestLog.GetInfo(i)
        if info and info.questID then QC.Found(info.questID) end
    end
end)
