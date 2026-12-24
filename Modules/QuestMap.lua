-- Quests from the data (Data/Quests.lua, QuestieDB's Forever database), the way Questie shows them: who gives
-- the quests you can take now ("!", by your level, race, class and the quests you have done; grey ones too
-- low for you, if you want them), where the objectives of the quests you carry are (the mobs to kill, the
-- objects to use, the mobs and objects that drop what is asked for), and who takes the ones you finished ("?").
local _, ns = ...
local L, Geo = ns.L, ns.Geo
local QM = {}
ns.QuestMap = QM

local QUESTS = ns.QUESTS or {}
local MAX_PER_QUEST = 80    -- objective marks per quest
local COLORS = { { 1, 0.82, 0.1 }, { 0.3, 0.8, 1 }, { 1, 0.4, 0.4 }, { 0.5, 1, 0.4 }, { 0.9, 0.5, 1 }, { 1, 0.6, 0.2 },
    { 0.4, 1, 0.9 }, { 1, 1, 1 } }

local completed, inLog, finished, logList = {}, {}, {}, {}
local untracked = {}   -- the quests of your log you do not track (the option to show only the tracked ones)
local Untracked, Standing, Knows
local giverMarks, objectiveMarks   -- built from the quest log; nil: to build again
local version, inInstance = 0, {}   -- (counts the builds; the marks of each kind by instance, made when asked)
local byUnit = {}   -- [npcID] = { need = {quests}, gives = {quests}, takes = {quests} } (tooltips, nameplates)
local doneParts = {}   -- [questID of your log] = { { [npcID] = true }, { [objectID] = true } }: its finished objectives' (DoneParts)
local dirty = true

--------------------------------------------------------------------------------------------------------------
-- What you have done, carry and can take
--------------------------------------------------------------------------------------------------------------

local function Scan()
    wipe(completed)
    wipe(inLog)
    wipe(finished)
    wipe(logList)
    if C_QuestLog.GetAllCompletedQuestIDs then
        for _, id in ipairs(C_QuestLog.GetAllCompletedQuestIDs() or {}) do completed[id] = true end
    end
    for i = 1, (C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0) do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID and info.questID > 0 then
            logList[#logList + 1] = info.questID
            inLog[info.questID] = true
            if C_QuestLog.IsComplete(info.questID) then finished[info.questID] = true end
        end
    end
    Untracked()
end

function Untracked()
    wipe(untracked)
    if not C_QuestLog.GetQuestWatchType then return end
    local leads = QM.Tracked()   -- (shown too, tracked or not)
    for _, id in ipairs(logList) do
        if id ~= leads and C_QuestLog.GetQuestWatchType(id) == nil then untracked[id] = true end
    end
end

-- whether a quest of your log is shown on the map and the minimap: all of them, or with "only tracked
-- quests", the ones you track
function QM.Shown(id)
    return not (untracked[id] and ns.Opt("trackedOnly"))
end

-- Whether a mark of the data is left to the game's ("Blizzard: quest marks"): who takes a quest that is done, when the
-- game places it, and with "Only what Blizzard lacks" what is in a zone where the game marks the quest.
function QM.Left(mark)
    if ns.Opt("dataMarks") == "off" then return ns.PlacesOf(mark.quest) ~= nil end
    if not ns.Opt("quests") then return false end
    if mark.turnIn then return ns.PlacesOf(mark.quest) ~= nil end
    return ns.Opt("dataGaps") and ns.PlacedIn(mark.quest, mark.m)
end
function QM.Drawn(mark) return QM.Shown(mark.quest) and not QM.Left(mark) end

-- the game's places of a quest, when the map leaves marks of the data to them: "Go there" and the search lead there
-- too, and not to those left out
function QM.ByGame(id)
    if ns.Opt("dataMarks") == "off" or (ns.Opt("dataGaps") and ns.Opt("quests")) then return ns.PlacesOf(id) end
end

local function Has(mask, bit) return mask == 0 or math.floor(mask / bit) % 2 == 1 end

-- your race and class as the data's masks (Forever's own races sit on bits 32 and 33)
local function RaceBit()
    local _, _, id = UnitRace("player")
    if id == 95 then return 2 ^ 32 elseif id == 96 then return 2 ^ 33 end
    return 2 ^ ((id or 1) - 1)
end
local function ClassBit()
    local _, _, id = UnitClass("player")
    return 2 ^ ((id or 1) - 1)
end

-- your standing with a faction (as the reputation panel counts it: 0 is the start of neutral); one you have not met
-- is at the start of neutral, or of hated for those that start below it (as Questie takes them)
local BELOW_NEUTRAL = { [87] = true, [576] = true, [910] = true, [941] = true, [970] = true, [978] = true, [1015] = true, [1171] = true }
function Standing(faction)
    local d = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(faction)
    if d and d.name and d.currentStanding then return d.currentStanding end
    if GetFactionInfoByID then
        local name, _, _, _, _, value = GetFactionInfoByID(faction)
        if name and value then return value end
    end
    return BELOW_NEUTRAL[faction] and -36000 or 0
end

-- whether you know a spell
function Knows(spell)
    if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spell) then return true end
    if IsPlayerSpell and IsPlayerSpell(spell) then return true end
    return IsSpellKnown and IsSpellKnown(spell) or false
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
        if r.skill and (ns.SkillLevel(r.skill[1]) or -1) < r.skill[2] then return false end   -- a profession, so far in it
        if r.spell and Knows(math.abs(r.spell)) ~= (r.spell > 0) then return false end      -- a spell known (or not)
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

-- too low to be worth it (grey in your quest log)
local function Trivial(q, level)
    return q[2] > 0 and q[2] < level - ns.TrivialRange()
end

-- the quest's name in your language when the game has it (it is asked for, for next time), else English
local asked = {}   -- (the game is asked for each quest once: the search wants hundreds of titles for every letter typed)
function QM.Title(id)
    local title = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
    if title and title ~= "" then return title end
    if C_QuestLog.RequestLoadQuestByID and not asked[id] then
        asked[id] = true
        C_QuestLog.RequestLoadQuestByID(id)
    end
    return (ns.QUEST_NAMES and ns.QUEST_NAMES[id]) or (QUESTS[id] and QUESTS[id][1]) or ("#" .. id)
end

-- where a quest meets an NPC: the quest's own place for it when the data has it elsewhere (q[19]: a Forever quest
-- with an NPC of Classic's, e.g. the Alliance's Call of Water in Westfall), else the NPC's places (every: all spawns)
local function Moved(q, npc)
    local o = q[19]
    if not o then return end
    for k = 1, #o - 3, 4 do
        if o[k] == npc then return { { o[k + 1], o[k + 2] / 1000, o[k + 3] / 1000 } } end
    end
end
local function NpcPlaces(q, npc, every)
    return Moved(q, npc) or (every and ns.Npcs.Spawns(npc) or ns.Npcs.Places(npc))
end

-- who gives or takes a quest, for you: a quest of both factions lists the Alliance's and the Horde's NPCs; those
-- friendly to you when there are any (else all: the data does not know their side)
local function OurNpcs(list)
    local ours
    for _, npc in ipairs(list) do
        if ns.Npcs.Friendly(npc) then
            ours = ours or {}
            ours[#ours + 1] = npc
        end
    end
    return ours or list
end

local function Marks(spawns, mark, cap, out)
    for i, s in ipairs(spawns) do
        if i > cap then break end
        local u, v = Geo.ToWorld(s[1], s[2], s[3])
        if u then
            local m = setmetatable({ u = u, v = v, m = s[1], x = s[2], y = s[3] }, { __index = mark })
            out[#out + 1] = m
        end
    end
end

local objectiveAreas   -- built from the objective marks; nil: to build again

-- The mobs and objects of the objectives of a quest you have finished already ({ [npcID] = true }, { [objectID]
-- = true }): their places are no longer shown, nor is the arrow sent there. The data's objectives (q[21]) are
-- matched to the game's by kind and order (the game's order within a kind is the data's); when the counts of a
-- kind differ nothing of it is left out. One that another objective still needs stays.
local KINDS = { monster = 1, object = 2, item = 3 }
local function DoneParts(id, q)
    local groups = q[21]
    if not (groups and C_QuestLog.GetQuestObjectives) then return end
    local game = { {}, {}, {} }
    for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
        local kind = KINDS[o.type]
        if kind then table.insert(game[kind], o.finished == true) end
    end
    local data = { {}, {}, {} }
    for _, g in ipairs(groups) do table.insert(data[g[1]], g) end
    local doneNpc, doneObj, needNpc, needObj = {}, {}, {}, {}
    for kind = 1, 3 do
        local same = #data[kind] == #game[kind]
        for i, g in ipairs(data[kind]) do
            local finished = same and game[kind][i]
            for _, n in ipairs(g[2]) do if finished then doneNpc[n] = true else needNpc[n] = true end end
            for _, o in ipairs(g[3]) do if finished then doneObj[o] = true else needObj[o] = true end end
        end
    end
    for n in pairs(needNpc) do doneNpc[n] = nil end
    for o in pairs(needObj) do doneObj[o] = nil end
    return doneNpc, doneObj
end

-- the marks of one quest of your log: its objectives, or who takes it once done
local function QuestMarks(id, q, done, color, doneNpc, doneObj, out)
    local N = ns.Npcs
    if done then
        for _, npc in ipairs(OurNpcs(q[8])) do Marks(NpcPlaces(q, npc), { quest = id, npc = npc, turnIn = true }, 6, out) end
        for _, obj in ipairs(q[9]) do Marks(N.ObjectPlaces(obj), { quest = id, object = obj, turnIn = true }, 6, out) end
        return
    end
    local before = #out
    for _, npc in ipairs(q[10]) do
        if not doneNpc[npc] then Marks(NpcPlaces(q, npc, true), { quest = id, npc = npc, color = color }, MAX_PER_QUEST, out) end
    end
    for _, obj in ipairs(q[11]) do
        if not doneObj[obj] then Marks(N.ObjectSpawns(obj), { quest = id, object = obj, color = color }, MAX_PER_QUEST, out) end
    end
    -- what it asks for that is bought, and where to get to
    for _, npc in ipairs(q[17] or {}) do Marks(N.Places(npc), { quest = id, npc = npc, color = color, buy = true }, 4, out) end
    local places = {}
    for k = 1, #(q[18] or {}) - 1, 2 do
        local coords = q[18][k + 1]
        for j = 1, #coords - 1, 2 do places[#places + 1] = { q[18][k], coords[j] / 1000, coords[j + 1] / 1000 } end
    end
    Marks(places, { quest = id, color = color, reach = true }, 6, out)
    for k = #out, before + MAX_PER_QUEST + 1, -1 do out[k] = nil end
end

-- the same as the quest stands now, without working out all the others (QuestLead.lua)
function QM.Spots(id)
    local q, out = QUESTS[id], {}
    if q then
        local doneNpc, doneObj = DoneParts(id, q)
        QuestMarks(id, q, C_QuestLog.IsComplete(id), COLORS[1], doneNpc or {}, doneObj or {}, out)
    end
    return out
end

local function Build()
    Scan()
    dirty = false
    version = version + 1
    inInstance = {}
    objectiveAreas = nil
    local level, race, class = UnitLevel("player") or 1, RaceBit(), ClassBit()
    local N = ns.Npcs
    -- quest givers: one mark per place, with every quest given there
    local byNpc, byObject, moved = {}, {}, {}   -- (moved: { npc, quest } given where the quest has its giver)
    for id, q in pairs(QUESTS) do
        if QM.Available(id, q, level, race, class) then
            for _, npc in ipairs(OurNpcs(q[6])) do
                if Moved(q, npc) then
                    moved[#moved + 1] = { npc, id }
                else
                    byNpc[npc] = byNpc[npc] or {}
                    table.insert(byNpc[npc], id)
                end
            end
            for _, obj in ipairs(q[7]) do
                byObject[obj] = byObject[obj] or {}
                table.insert(byObject[obj], id)
            end
        end
    end
    wipe(byUnit)
    local function Index(npc, kind, id)
        byUnit[npc] = byUnit[npc] or { need = {}, gives = {}, takes = {} }
        table.insert(byUnit[npc][kind], id)
    end
    for npc, quests in pairs(byNpc) do
        for _, id in ipairs(quests) do Index(npc, "gives", id) end
    end
    for _, g in ipairs(moved) do Index(g[1], "gives", g[2]) end
    wipe(doneParts)
    for _, id in ipairs(logList) do
        local q = QUESTS[id]
        if q then
            local doneNpc, doneObj = DoneParts(id, q)
            doneParts[id] = { doneNpc or {}, doneObj or {} }
            for _, npc in ipairs(finished[id] and OurNpcs(q[8]) or q[10]) do
                if finished[id] or not doneParts[id][1][npc] then Index(npc, finished[id] and "takes" or "need", id) end
            end
        end
    end
    giverMarks = {}
    local function Giver(quests, mark, spawns)
        local trivial = true
        for _, id in ipairs(quests) do
            if not Trivial(QUESTS[id], level) then trivial = false end
        end
        table.sort(quests, function(a, b) return QUESTS[a][2] < QUESTS[b][2] end)
        mark.quests, mark.trivial = quests, trivial
        Marks(spawns, mark, 6, giverMarks)
    end
    -- (one mark for each place of who gives them, not each spawn: Npcs.Places)
    for npc, quests in pairs(byNpc) do Giver(quests, { npc = npc }, N.Places(npc)) end
    for obj, quests in pairs(byObject) do Giver(quests, { object = obj }, N.ObjectPlaces(obj)) end
    for _, g in ipairs(moved) do Giver({ g[2] }, { npc = g[1] }, Moved(QUESTS[g[2]], g[1])) end
    -- the quests you carry: their objectives, or who takes them once done
    objectiveMarks = {}
    for i, id in ipairs(logList) do
        local q = QUESTS[id]
        if q then
            QuestMarks(id, q, finished[id], COLORS[(i - 1) % #COLORS + 1], doneParts[id][1], doneParts[id][2], objectiveMarks)
        end
    end
end

function QM.Givers()
    if dirty or not giverMarks then Build() end
    return giverMarks
end

function QM.Objectives()
    if dirty or not objectiveMarks then Build() end
    return objectiveMarks
end

function QM.InLog() if dirty then Build() end return logList end

-- The marks of one kind ("givers" or "objectives") on one continent (instance), and the version of the marks
-- (it changes whenever they are built again): for the minimap, which needs only where you are, often.
function QM.In(kind, instance)
    local all = kind == "givers" and QM.Givers() or QM.Objectives()
    local key = kind .. instance
    local list = inInstance[key]
    if not list then
        list = {}
        for _, mark in ipairs(all) do
            if Geo.Instance(mark.m) == instance then list[#list + 1] = mark end
        end
        inInstance[key] = list
    end
    return list, version
end

-- what an NPC means for your quests: { need = {...}, gives = {...}, takes = {...} } or nil
function QM.ForNpc(npc)
    if dirty then Build() end
    return byUnit[npc]
end

--------------------------------------------------------------------------------------------------------------
-- On the map
--------------------------------------------------------------------------------------------------------------

local function InBox(m, u0, v0, u1, v1) return m.u > u0 and m.u < u1 and m.v > v0 and m.v < v1 end

local function WhoName(mark)
    if mark.reach then return QM.Title(mark.quest) end
    if mark.npc then return ns.Npcs.Name(mark.npc) end
    local o = ns.OBJECTS and ns.OBJECTS[mark.object]
    return o and o[1] or "?"
end

local function QuestLine(id)
    local q = QUESTS[id]
    local r, g, b = ns.LevelColor(q[2] > 0 and q[2] or (UnitLevel("player") or 1))
    return ("[%d] %s"):format(q[2], QM.Title(id)), r, g, b
end

local function Navigate(mark)
    ns.Waypoints.Add(mark.m, mark.x, mark.y, WhoName(mark), { navigate = true, temp = true })
end

-- a quest of your log: its colour on the map, and whether it is ready to turn in
function QM.Color(id)
    for i, q in ipairs(QM.InLog()) do
        if q == id then return COLORS[(i - 1) % #COLORS + 1] end
    end
end
function QM.IsFinished(id)
    if dirty then Build() end
    return finished[id] == true
end

-- where to go for a quest of your log: its nearest objective, or who takes it once it is done (a mark; nil:
-- the data knows no place)
function QM.Next(id)
    local u, v = Geo.UnitPosition("player")
    local done, best, bd = QM.IsFinished(id), nil, nil
    local game = QM.ByGame(id)
    for _, p in ipairs(game or {}) do
        local d = u and (p.u - u) ^ 2 + (p.v - v) ^ 2 or 0
        if not bd or d < bd then best, bd = { u = p.u, v = p.v, m = p.m, x = p.x, y = p.y, quest = id, reach = true }, d end
    end
    for _, m in ipairs(QM.Objectives()) do
        if m.quest == id and (m.turnIn == true) == done and not (game and QM.Left(m)) then
            local d = u and (m.u - u) ^ 2 + (m.v - v) ^ 2 or 0
            if not bd or d < bd then best, bd = m, d end
        end
    end
    if best then return best end
    -- no mark of Zmap's: the game's own mark of it on some zone, else (done) who takes it in the data
    local function Nearest(m, x, y, mark)
        local mu, mv = Geo.ToWorld(m, x, y)
        local d = mu and (u and (mu - u) ^ 2 + (mv - v) ^ 2 or 0)
        if d and (not bd or d < bd) then
            mark.u, mark.v, mark.m, mark.x, mark.y, mark.quest = mu, mv, m, x, y, id
            best, bd = mark, d
        end
    end
    for _, p in ipairs(ns.PlacesOf(id) or {}) do Nearest(p.m, p.x, p.y, { reach = true }) end
    local q = QUESTS[id]
    if not best and q then
        local skip = not done and QM.Objectives() and doneParts[id] and doneParts[id][1] or {}
        for _, npc in ipairs(done and OurNpcs(q[8]) or q[10]) do
            if not skip[npc] then
                for _, s in ipairs(NpcPlaces(q, npc, true)) do Nearest(s[1], s[2], s[3], { npc = npc, turnIn = done or nil }) end
            end
        end
    end
    return best
end

-- who takes a quest (the data's): { name, m, x, y, u, v, npc | object } of the place nearest to you; nil when the
-- data does not say
function QM.TurnIn(id)
    local q = QUESTS[id]
    if not q then return end
    local pu, pv = Geo.UnitPosition("player")
    local best, bd
    local function Try(places, who)
        for _, s in ipairs(places) do
            local u, v = Geo.ToWorld(s[1], s[2], s[3])
            local d = u and (pu and (u - pu) ^ 2 + (v - pv) ^ 2 or 0)
            if d and (not bd or d < bd) then
                best, bd = { m = s[1], x = s[2], y = s[3], u = u, v = v, npc = who.npc, object = who.object }, d
            end
        end
    end
    for _, npc in ipairs(OurNpcs(q[8])) do Try(NpcPlaces(q, npc), { npc = npc }) end
    for _, obj in ipairs(q[9]) do Try(ns.Npcs.ObjectPlaces(obj), { object = obj }) end
    if best then best.name = WhoName(best) end
    return best
end

-- the arrow and the map to who takes it
function QM.GoToTurnIn(id)
    local t = QM.TurnIn(id)
    if not t then return false end
    ns.Map.GoTo(t.u, t.v, math.max(ns.Map.Zoom(), 6))
    Navigate(t)
    return true
end

-- one quest of your log stands out on the map (its marks and areas; the others dim), nil: none
local highlight
function QM.Highlight(id)
    if highlight == id then return end
    highlight = id
    if QM.objectivesLayer then QM.objectivesLayer:Update() end
    ns.QuestPointed()
end
function QM.Highlighted() return highlight end

-- the map there, and the arrow
function QM.GoTo(id)
    local mark = QM.Next(id)
    if not mark then return false end
    ns.Map.GoTo(mark.u, mark.v, math.max(ns.Map.Zoom(), 6))
    Navigate(mark)
    return true
end

local givers = ns.Pins.New("givers", { land = true, level = 48, size = 20, option = "available", minZoom = 3, cull = true })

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
    if not (inLog[id] and C_QuestLog.SetSelectedQuest and GetQuestLogQuestText) then return end
    local old = C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
    C_QuestLog.SetSelectedQuest(id)
    local _, objectives = GetQuestLogQuestText()
    if old and old ~= 0 then C_QuestLog.SetSelectedQuest(old) end
    if type(objectives) == "string" and objectives ~= "" then return objectives end
end
function QM.Text(id)
    local q = QUESTS[id]
    local translated = ns.QUEST_TEXT and ns.QUEST_TEXT[id]
    return LogText(id) or translated or (q and q[22] ~= "" and q[22]) or nil
end

local function Details(tip, id)
    local q = QUESTS[id]
    if not q then return end
    tip:AddLine(L.QUEST_DETAIL_LEVELS:format(q[2], q[3], id), 0.6, 0.6, 0.6)
    local text = QM.Text(id)
    if text then tip:AddLine(text, 1, 1, 1, true) end
    local t = QM.TurnIn(id)
    if t then tip:AddLine(L.TURN_IN:format(("%s (%s)"):format(t.name, Geo.Name(t.m))), 0.4, 1, 0.4, true) end
end

function givers:Tooltip(pin, tip)
    local mark = pin.mark
    local shift = IsShiftKeyDown()
    tip:SetText(WhoName(mark), 1, 1, 1)
    tip:AddLine(L.QUESTS_HERE, 0.7, 0.7, 0.7)
    for _, id in ipairs(mark.quests) do
        tip:AddLine(QuestLine(id))
        if shift then Details(tip, id) end
    end
    tip:AddLine(("%s  %s"):format(Geo.Name(mark.m), ns.Coords(mark.x, mark.y)), 0.6, 0.6, 0.6)
    tip:AddLine(L.CLICK_NAVIGATE, 0.6, 0.6, 0.6)
    if not shift then tip:AddLine(L.QUEST_SHIFT_DETAILS, 0.6, 0.6, 0.6) end
end

function givers:OnClick(pin, button)
    if button == "LeftButton" then Navigate(pin.mark) end
end

--------------------------------------------------------------------------------------------------------------
-- Objective areas: a quest's mobs and objects as the area round each group of them (the way Questie shows
-- them), filled in the quest's colour and outlined, with one mark in its middle for what it is. Worked out on
-- the canvas (its units are the same yards across and down), drawn as bands across, the outline over them.
--------------------------------------------------------------------------------------------------------------

local W, H = Geo.W, Geo.H
local AREA_GAP = 3       -- canvas units (about 135 yards): spawns nearer than this to one of a group are in it
local AREA_PAD = 1.2     -- canvas units round each spawn
local AREA_FILL, AREA_EDGE = 0.2, 0.8

-- the convex hull of points { x1, y1, x2, y2, ... } (Andrew's monotone chain), as such a list
local function Hull(pts)
    local p = {}
    for i = 1, #pts - 1, 2 do p[#p + 1] = { pts[i], pts[i + 1] } end
    table.sort(p, function(a, b) return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]) end)
    local function Cross(o, a, b) return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1]) end
    local h = {}
    for _, q in ipairs(p) do
        while #h >= 2 and Cross(h[#h - 1], h[#h], q) <= 0 do h[#h] = nil end
        h[#h + 1] = q
    end
    local lower = #h + 1
    for i = #p - 1, 1, -1 do
        while #h >= lower and Cross(h[#h - 1], h[#h], p[i]) <= 0 do h[#h] = nil end
        h[#h + 1] = p[i]
    end
    h[#h] = nil
    local out = {}
    for _, q in ipairs(h) do out[#out + 1], out[#out + 2] = q[1], q[2] end
    return out
end

-- { hull, mark (the spawn nearest its middle: its tooltip, where a click leads), color, u, v, u0, v0, u1, v1 }
function QM.Areas()
    if objectiveAreas and not dirty then return objectiveAreas end
    local byQuest = {}
    for _, m in ipairs(QM.Objectives()) do
        if not (m.turnIn or m.buy or m.reach) then
            byQuest[m.quest] = byQuest[m.quest] or {}
            table.insert(byQuest[m.quest], m)
        end
    end
    objectiveAreas = {}
    for _, marks in pairs(byQuest) do
        -- the groups (union-find over the spawns near each other)
        local parent = {}
        local function Root(i)
            while parent[i] ~= i do
                parent[i] = parent[parent[i]]
                i = parent[i]
            end
            return i
        end
        for i = 1, #marks do parent[i] = i end
        for i = 1, #marks do
            for j = i + 1, #marks do
                local dx, dy = (marks[i].u - marks[j].u) * W, (marks[i].v - marks[j].v) * H
                if dx * dx + dy * dy < AREA_GAP * AREA_GAP then parent[Root(i)] = Root(j) end
            end
        end
        local groups = {}
        for i, m in ipairs(marks) do
            local r = Root(i)
            groups[r] = groups[r] or {}
            table.insert(groups[r], m)
        end
        for _, group in pairs(groups) do
            local pts, cx, cy = {}, 0, 0
            for _, m in ipairs(group) do
                local x, y = m.u * W, m.v * H
                cx, cy = cx + x / #group, cy + y / #group
                for k = 0, 7 do
                    pts[#pts + 1] = x + math.cos(k * math.pi / 4) * AREA_PAD
                    pts[#pts + 1] = y + math.sin(k * math.pi / 4) * AREA_PAD
                end
            end
            local best, bd
            for _, m in ipairs(group) do
                local d = (m.u * W - cx) ^ 2 + (m.v * H - cy) ^ 2
                if not bd or d < bd then best, bd = m, d end
            end
            local hull = Hull(pts)
            local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
            for i = 1, #hull - 1, 2 do
                x0, x1 = math.min(x0, hull[i]), math.max(x1, hull[i])
                y0, y1 = math.min(y0, hull[i + 1]), math.max(y1, hull[i + 1])
            end
            objectiveAreas[#objectiveAreas + 1] = { hull = hull, mark = best, color = best.color, u = cx / W, v = cy / H,
                u0 = x0 / W, v0 = y0 / H, u1 = x1 / W, v1 = y1 / H }
        end
    end
    return objectiveAreas
end

local areaFrame, areaBands, areaUsed = nil, {}, 0
local areaLines = ns.Pins.Lines()

local function ClearAreas()
    for i = 1, areaUsed do areaBands[i]:Hide() end
    areaUsed = 0
    areaLines:Clear()
end

local function DrawArea(a, dim)   -- (dim: how much of its colour is left when another quest stands out)
    dim = dim or 1
    if not areaFrame then
        areaFrame = CreateFrame("Frame", nil, ns.Map.Canvas())
        areaFrame:SetAllPoints()
        areaFrame:SetFrameLevel(ns.Art.levelTop - 2)   -- (under the outlines and the pins)
    end
    local c, hull = a.color, a.hull
    local ymin, ymax = a.v0 * H, a.v1 * H
    local band = math.max(3 / ns.Map.K(), (ymax - ymin) / 48)   -- (about 3 pixels on screen; 48 at most)
    local y = ymin
    while y < ymax do
        local yc, xmin, xmax = y + band / 2, math.huge, -math.huge
        for i = 1, #hull - 1, 2 do
            local j = i + 2 > #hull and 1 or i + 2
            local x1, y1, x2, y2 = hull[i], hull[i + 1], hull[j], hull[j + 1]
            if (y1 <= yc and y2 > yc) or (y2 <= yc and y1 > yc) then
                local x = x1 + (yc - y1) * (x2 - x1) / (y2 - y1)
                xmin, xmax = math.min(xmin, x), math.max(xmax, x)
            end
        end
        if xmax > xmin then
            areaUsed = areaUsed + 1
            local tex = areaBands[areaUsed]
            if not tex then
                tex = areaFrame:CreateTexture(nil, "ARTWORK")
                areaBands[areaUsed] = tex
            end
            tex:SetColorTexture(c[1], c[2], c[3], AREA_FILL * dim)
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", areaFrame, "TOPLEFT", xmin, -y)
            tex:SetSize(xmax - xmin, math.min(band, ymax - y))
            tex:Show()
        end
        y = y + band
    end
    for i = 1, #hull - 1, 2 do
        local j = i + 2 > #hull and 1 or i + 2
        areaLines:Add(hull[i] / W, hull[i + 1] / H, hull[j] / W, hull[j + 1] / H, c[1], c[2], c[3], AREA_EDGE * dim, 2)
    end
end

-- for the tests: the outline's pieces and the bands drawn
function QM.AreasShown()
    return #areaLines.active, areaUsed
end

local BUY_ICON = "Interface\\Icons\\INV_Misc_Coin_01"
-- "Zmap: objectives", as areas (each group of its mobs and objects outlined, with a mark in its middle) or as dots (one
-- for each of them); with both, who takes a quest that is done, what is bought and where to get to.
local objectives = ns.Pins.New("objectives", { level = 47, size = 14, minZoom = 3, cull = true })
QM.objectivesLayer = objectives
function objectives:Shown()
    return ns.Opt("dataMarks") ~= "off" and ns.Map.Zoom() >= self.minZoom
end
-- (up to 1.7.13: "objectives" showed them, "objectiveAreas" as areas or as dots)
ns.On("ZMAP_DB", function()
    local o = ns.db.opt
    if o.objectives == nil and o.objectiveAreas == nil then return end
    o.dataMarks = o.objectives == false and "off" or o.objectiveAreas == false and "dots" or "areas"
    o.objectives, o.objectiveAreas = nil, nil
end)
local DIM = 0.25   -- (the other quests, while one stands out)

function objectives:Refresh()
    self:ReleaseAll()
    ClearAreas()
    local u0, v0, u1, v1 = ns.Pins.ViewBox()
    local areas = ns.Opt("dataMarks") == "areas"
    local hi = highlight
    local function Fade(quest) return hi and quest ~= hi and DIM or 1 end
    local function Grow(quest) return hi and quest == hi and 1.4 or 1 end
    if areas then
        for _, a in ipairs(QM.Areas()) do
            if a.u1 > u0 and a.u0 < u1 and a.v1 > v0 and a.v0 < v1 and QM.Drawn(a.mark) then
                DrawArea(a, Fade(a.mark.quest))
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

function objectives:OnHidden() ClearAreas() end

function objectives:Tooltip(pin, tip)
    local mark = pin.mark
    tip:SetText(WhoName(mark), 1, 1, 1)
    if mark.turnIn then
        tip:AddLine(L.TURN_IN:format(QM.Title(mark.quest)), 0.4, 1, 0.4, true)
    else
        if mark.buy then tip:AddLine(L.QUEST_BUY, 1, 0.82, 0) end
        if mark.reach then tip:AddLine(L.QUEST_REACH, 1, 0.82, 0) else tip:AddLine(QuestLine(mark.quest)) end
        for _, o in ipairs(C_QuestLog.GetQuestObjectives(mark.quest) or {}) do
            if o.text and o.text ~= "" then
                if o.finished then tip:AddLine(o.text, 0.5, 0.5, 0.5, true) else tip:AddLine(o.text, 1, 1, 1, true) end
            end
        end
    end
    if IsShiftKeyDown() then
        Details(tip, mark.quest)
    else
        tip:AddLine(L.QUEST_SHIFT_DETAILS, 0.6, 0.6, 0.6)
    end
    tip:AddLine(ns.Opt("gameTracks") ~= "off" and L.QUEST_HINT_TRACK or L.QUEST_HINT, 0.6, 0.6, 0.6)
end

-- a quest of your log: its details in Zmap's quest log (QM.Click); with Ctrl, the arrow there
function objectives:OnClick(pin, button)
    if button ~= "LeftButton" then return end
    if IsControlKeyDown() then Navigate(pin.mark) else QM.Click(pin.mark.quest) end
end

local function Changed()
    dirty = true
    givers:Update()
    objectives:Update()
    ns.Fire("ZMAP_QUESTS")   -- (the quests panel)
end
-- What a giver really offers, told by the game as you talk to it: the quests of the data it gives that it does not
-- offer are left off the map (the data cannot know all that holds a quest back). They come back on a level up, or
-- when you turn in a quest to that giver or one it gave (the next step of a chain); other turn-ins keep them off.
local function TalkingTo()
    local guid = UnitGUID("npc")
    if not guid or (issecretvalue and issecretvalue(guid)) then return end
    local kind, _, _, _, _, npc = strsplit("-", guid)
    return kind == "Creature" and tonumber(npc) or nil
end
local function Offered(npc, questIDs)
    if not npc then return end
    local offered = {}
    for _, id in ipairs(questIDs) do
        offered[id] = true
        ns.QuestContent.Found(id)
    end
    local level, race, class = UnitLevel("player") or 1, RaceBit(), ClassBit()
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
    if changed then
        dirty = true
        givers:Update()
    end
end
local listed = {}   -- [npcID] = when it showed its list of quests (picking one from it opens that quest's details)
ns.On("GOSSIP_SHOW", function()
    if not (C_GossipInfo and C_GossipInfo.GetAvailableQuests) then return end
    local ids = {}
    for _, info in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do ids[#ids + 1] = info.questID end
    local npc = TalkingTo()
    if npc then listed[npc] = GetTime() end
    Offered(npc, ids)
end)
ns.On("QUEST_GREETING", function()
    local ids = {}
    for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
        ids[#ids + 1] = select(5, GetAvailableQuestInfo(i))
    end
    local npc = TalkingTo()
    if npc then listed[npc] = GetTime() end
    Offered(npc, ids)
end)
-- a giver with a single quest opens it straight away: that is all it offers
ns.On("QUEST_DETAIL", function()
    local npc, id = TalkingTo(), GetQuestID and GetQuestID()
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
    if key == "trivial" then givers:Update() end
    if key == "repeatable" or key == "questContent" then
        dirty = true
        givers:Update()
    end
    if key == "dataMarks" or key == "dataGaps" or key == "trackedOnly" or key == "quests" then
        objectives:Update()
    end
end)
ns.On("QUEST_POI_UPDATE", ns.Debounce(0.5, function() objectives:Update() end))   -- (the game learned where a quest is)
ns.On("ZMAP_SHOW", function() dirty = true end)
-- tracking a quest or not: only what is shown changes
local tracking = ns.Debounce(0.2, function()
    Untracked()
    if not ns.Opt("trackedOnly") then return end
    objectives:Update()
    ns.Fire("ZMAP_TRACKING")   -- (the game's marks and areas: Quests.lua)
end)
ns.On("QUEST_WATCH_UPDATE", tracking)
ns.On("QUEST_WATCH_LIST_CHANGED", tracking)
ns.On("SUPER_TRACKING_CHANGED", tracking)
