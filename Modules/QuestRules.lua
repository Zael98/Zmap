-- Which quests of the data you can take now: by your level, race, class, professions, spells and standings, and by what
-- you have done and carry, as Questie decides it; and what the quest givers themselves say as you talk to them.
local _, ns = ...
local QM = ns.QuestMap

local QUESTS = ns.QUESTS or {}
local completed, inLog = QM.completed, QM.inLog

local function Has(mask, bit) return mask == 0 or math.floor(mask / bit) % 2 == 1 end

-- your race and class as the data's masks (Forever's own races sit on bits 32 and 33)
local FOREVER = { [ns.You.HIGH_ORDER] = 2 ^ 32, [ns.You.WINDSHAPER] = 2 ^ 33 }
local function RaceBit()
    local id = ns.You.Race() or 1
    return FOREVER[id] or 2 ^ (id - 1)
end
local function ClassBit() return 2 ^ ((select(3, UnitClass("player")) or 1) - 1) end

-- you, as QM.Available takes it: level, race, class
function QM.Who() return ns.You.Level(), RaceBit(), ClassBit() end

-- your standing with a faction (as the reputation panel counts it: 0 is the start of neutral); one you have not met
-- is at the start of neutral, or of hated for those that start below it (as Questie takes them)
local BELOW_NEUTRAL = { [87] = true, [576] = true, [910] = true, [941] = true, [970] = true, [978] = true, [1015] = true, [1171] = true }
local function Standing(faction)
    local d = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(faction)
    if d and d.name and d.currentStanding then return d.currentStanding end
    if GetFactionInfoByID then
        local name, _, _, _, _, value = GetFactionInfoByID(faction)
        if name and value then return value end
    end
    return BELOW_NEUTRAL[faction] and -36000 or 0
end

-- { name, level, required level, races, classes, givers, giver objects, takers, taker objects, mobs, objects,
--   any-of prerequisites, all-of prerequisites, exclusive with, highest level, flags, sellers, places, NPC places,
--   what else holds it back (Data/Quests.lua) }
function QM.Available(id, q, level, race, class)
    if completed[id] or inLog[id] then return false end
    if ns.QuestContent.Hides(id) then return false end       -- of a raid or an event that is not open yet
    if ns.char.notOffered and ns.char.notOffered[id] then return false end   -- (its giver did not offer it)
    if q[16] % 2 == 1 and not ns.Opt("repeatable") then return false end    -- repeatable: only when asked for
    if math.floor(q[16] / 2) % 2 == 1 then return false end   -- needs a specialization or a profession rank
    if math.floor(q[16] / 8) % 2 == 1 then return false end   -- a holiday's
    if q[16] >= 16 then return false end                       -- Questie hides it on the map
    if level < q[3] or (q[15] > 0 and level > q[15]) then return false end
    if not Has(q[4], race) or not Has(q[5], class) then return false end
    if #q[12] > 0 then
        local any = false
        for _, p in ipairs(q[12]) do
            if completed[p] then any = true break end
        end
        if not any then return false end
    end
    for _, p in ipairs(q[13]) do
        if not completed[p] then return false end
    end
    for _, x in ipairs(q[14]) do
        if completed[x] or inLog[x] then return false end
    end
    local r = q[20]
    if r then
        if r.next and (completed[r.next] or inLog[r.next]) then return false end          -- its follow-up is done or taken
        if r.parent and not inLog[r.parent] then return false end                         -- only with its parent in the log
        if r.crumbFor and (completed[r.crumbFor] or inLog[r.crumbFor]) then return false end   -- a breadcrumb to a quest done or taken
        for _, c in ipairs(r.crumbs or {}) do
            if inLog[c] then return false end                                             -- you carry a breadcrumb to it
        end
        if r.disabledBy and inLog[r.disabledBy] then return false end
        if r.untilDone and completed[r.untilDone] then return false end
        if r.startWith and not (completed[r.startWith] or inLog[r.startWith]) then return false end
        if r.skill and (ns.You.Skill(r.skill[1]) or -1) < r.skill[2] then return false end   -- a profession, so far in it
        if r.spell and ns.You.Knows(math.abs(r.spell)) ~= (r.spell > 0) then return false end   -- a spell known (or not)
        if r.minRep and Standing(r.minRep[1]) < r.minRep[2] then return false end
        if r.maxRep and Standing(r.maxRep[1]) >= r.maxRep[2] then return false end
    end
    return true
end

-- how many levels below yours still count, as the game's own quest colours have it (GetQuestGreenRange is not in
-- Forever's client)
function ns.TrivialRange()
    return UnitQuestTrivialLevelRange and UnitQuestTrivialLevelRange("player") or 8
end

--------------------------------------------------------------------------------------------------------------
-- What a giver really offers
--------------------------------------------------------------------------------------------------------------

-- The game tells it as you talk to one: the quests of the data it gives that it does not
-- offer are left off the map (the data cannot know all that holds a quest back). They come back on a level up, or
-- when you turn in a quest to that giver or one it gave (the next step of a chain); other turn-ins keep them off.
local function Offered(npc, questIDs)
    if not npc then return end
    local offered = {}
    for _, id in ipairs(questIDs) do
        offered[id] = true
        ns.QuestContent.Found(id)
    end
    local level, race, class = QM.Who()
    local changed = false
    for id, q in pairs(QUESTS) do
        for _, giver in ipairs(q[6]) do
            if giver == npc and not offered[id] and QM.Available(id, q, level, race, class) then
                ns.char.notOffered = ns.char.notOffered or {}
                ns.char.notOffered[id] = true
                changed = true
            end
        end
    end
    if changed then QM.GiversChanged() end
end
local listed = {}   -- [npcID] = when it showed its list of quests (picking one from it opens that quest's details)
local function Listed(questIDs)
    local npc = ns.NpcID(UnitGUID("npc"))
    if npc then listed[npc] = GetTime() end
    Offered(npc, questIDs)
end
ns.On("GOSSIP_SHOW", function()
    if not (C_GossipInfo and C_GossipInfo.GetAvailableQuests) then return end
    local ids = {}
    for _, info in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do ids[#ids + 1] = info.questID end
    Listed(ids)
end)
ns.On("QUEST_GREETING", function()
    local ids = {}
    for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
        ids[#ids + 1] = select(5, GetAvailableQuestInfo(i))
    end
    Listed(ids)
end)
-- a giver with a single quest opens it straight away: that is all it offers
ns.On("QUEST_DETAIL", function()
    local npc, id = ns.NpcID(UnitGUID("npc")), GetQuestID and GetQuestID()
    if npc and id and id > 0 and not (listed[npc] and GetTime() - listed[npc] < 60) then Offered(npc, { id }) end
end)
ns.On("PLAYER_LEVEL_UP", function() if ns.char.notOffered then wipe(ns.char.notOffered) end end)
ns.On("QUEST_TURNED_IN", function(questID)
    local done, learned = QUESTS[questID], ns.char.notOffered
    if not (done and learned) then return end
    local near = {}
    for _, npc in ipairs(done[6]) do near[npc] = true end
    for _, npc in ipairs(done[8]) do near[npc] = true end
    for id in pairs(learned) do
        for _, giver in ipairs(QUESTS[id] and QUESTS[id][6] or {}) do
            if near[giver] then learned[id] = nil break end
        end
    end
end)
