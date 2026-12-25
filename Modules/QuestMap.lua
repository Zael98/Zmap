-- Quests from the data (Data/Quests.lua, QuestieDB's Forever database), the way Questie shows them: who gives
-- the quests you can take now ("!", by your level, race, class and the quests you have done; grey ones too
-- low for you, if you want them), where the objectives of the quests you carry are (the mobs to kill, the
-- objects to use, the mobs and objects that drop what is asked for), and who takes the ones you finished ("?").
-- Here, which marks there are and where a quest leads next. QuestRules.lua says which quests you can take;
-- QuestAreas.lua and QuestMarks.lua draw them.
local _, ns = ...
local L, Geo, Log = ns.L, ns.Geo, ns.QuestLog
local QM = {}
ns.QuestMap = QM

local QUESTS = ns.QUESTS or {}
local MAX_PER_QUEST = 80    -- objective marks per quest
local COLORS = { { 1, 0.82, 0.1 }, { 0.3, 0.8, 1 }, { 1, 0.4, 0.4 }, { 0.5, 1, 0.4 }, { 0.9, 0.5, 1 }, { 1, 0.6, 0.2 },
    { 0.4, 1, 0.9 }, { 1, 1, 1 } }

local completed, inLog, finished, logList = {}, {}, {}, {}
QM.completed, QM.inLog = completed, inLog   -- (for QuestRules.lua: filled again with each build, never replaced)
local untracked = {}   -- the quests of your log you do not track (the option to show only the tracked ones)
local giverMarks, objectiveMarks   -- built from the quest log; nil: to build again
local version, inInstance = 0, {}   -- (counts the builds; the marks of each kind by instance, made when asked)
local byUnit = {}   -- [npcID] = { need = {quests}, gives = {quests}, takes = {quests} } (tooltips, nameplates)
local doneParts = {}   -- [questID of your log] = { { [npcID] = true }, { [objectID] = true } }: its finished objectives' (DoneParts)
local dirty = true

--------------------------------------------------------------------------------------------------------------
-- What you have done and carry
--------------------------------------------------------------------------------------------------------------

function QM.ReadTracked()
    wipe(untracked)
    local leads = QM.Tracked()   -- (shown too, tracked or not)
    for _, id in ipairs(logList) do
        if id ~= leads and not Log.IsWatched(id) then untracked[id] = true end
    end
end

local function Scan()
    wipe(completed)
    wipe(inLog)
    wipe(finished)
    for _, id in ipairs(C_QuestLog.GetAllCompletedQuestIDs() or {}) do completed[id] = true end
    logList = Log.IDs()
    for _, id in ipairs(logList) do
        inLog[id] = true
        finished[id] = C_QuestLog.IsComplete(id) or nil
    end
    QM.ReadTracked()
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

--------------------------------------------------------------------------------------------------------------
-- The marks
--------------------------------------------------------------------------------------------------------------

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
            local isDone = same and game[kind][i]
            for _, n in ipairs(g[2]) do if isDone then doneNpc[n] = true else needNpc[n] = true end end
            for _, o in ipairs(g[3]) do if isDone then doneObj[o] = true else needObj[o] = true end end
        end
    end
    for n in pairs(needNpc) do doneNpc[n] = nil end
    for o in pairs(needObj) do doneObj[o] = nil end
    return doneNpc, doneObj
end

-- who takes a quest (cap: at most so many places of each)
local function TakerMarks(id, q, cap, out)
    for _, npc in ipairs(OurNpcs(q[8])) do Marks(NpcPlaces(q, npc), { quest = id, npc = npc, turnIn = true }, cap, out) end
    for _, obj in ipairs(q[9]) do Marks(ns.Npcs.ObjectPlaces(obj), { quest = id, object = obj, turnIn = true }, cap, out) end
end

-- the marks of one quest of your log: its objectives, or who takes it once done
local function QuestMarks(id, q, done, color, doneNpc, doneObj, out)
    if done then return TakerMarks(id, q, 6, out) end
    local N = ns.Npcs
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
    local level, race, class = QM.Who()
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

-- something they depend on changed: built again when they are next asked for
function QM.Outdate() dirty = true end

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
-- Where a quest leads
--------------------------------------------------------------------------------------------------------------

-- what a mark is: an NPC, an object, or (a place to get to) its quest
function QM.WhoName(mark)
    if mark.reach then return QM.Title(mark.quest) end
    if mark.npc then return ns.Npcs.Name(mark.npc) end
    local o = ns.OBJECTS and ns.OBJECTS[mark.object]
    return o and o[1] or "?"
end

-- the arrow to it
function QM.Navigate(mark) ns.Waypoints.Go(mark.m, mark.x, mark.y, QM.WhoName(mark)) end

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

-- the mark nearest to you (the first: where you are is not known)
local function Nearest(marks)
    local u, v = Geo.UnitPosition("player")
    return (ns.Least(marks, function(m) return u and (m.u - u) ^ 2 + (m.v - v) ^ 2 or 0 end))
end

-- where to go for a quest of your log: its nearest objective, or who takes it once it is done (a mark; nil:
-- the data knows no place)
function QM.Next(id)
    local done, game, marks = QM.IsFinished(id), QM.ByGame(id), {}
    local function AddGame()
        for _, p in ipairs(ns.PlacesOf(id) or {}) do
            marks[#marks + 1] = { u = p.u, v = p.v, m = p.m, x = p.x, y = p.y, quest = id, reach = true }
        end
    end
    if game then AddGame() end
    for _, m in ipairs(QM.Objectives()) do
        if m.quest == id and (m.turnIn == true) == done and not (game and QM.Left(m)) then marks[#marks + 1] = m end
    end
    -- no mark of Zmap's: the game's own marks of it, else whom it wants in the data (done: who takes it)
    if not marks[1] then AddGame() end
    local q = QUESTS[id]
    if not marks[1] and q then
        local skip = not done and doneParts[id] and doneParts[id][1] or {}
        for _, npc in ipairs(done and OurNpcs(q[8]) or q[10]) do
            if not skip[npc] then Marks(NpcPlaces(q, npc, true), { quest = id, npc = npc, turnIn = done or nil }, math.huge, marks) end
        end
    end
    return Nearest(marks)
end

-- who takes a quest (the data's): the mark of the place nearest to you, with its name; nil when the data does not say
function QM.TurnIn(id)
    local q, marks = QUESTS[id], {}
    if q then TakerMarks(id, q, math.huge, marks) end
    local best = Nearest(marks)
    if best then best.name = QM.WhoName(best) end
    return best
end

-- the arrow and the map to who takes it
function QM.GoToTurnIn(id)
    local t = QM.TurnIn(id)
    if not t then return end
    ns.Map.Show(t.u, t.v)
    QM.Navigate(t)
end

-- the map to where it leads next, and the arrow
function QM.GoTo(id)
    local mark = QM.Next(id)
    if not mark then return ns.Print(L.QUEST_NOWHERE) end
    ns.Map.Show(mark.u, mark.v)
    QM.Navigate(mark)
end
