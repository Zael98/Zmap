-- "Blizzard: tracking": the quest the game leads you to (super-tracked), with its arrow on the minimap and its marker in
-- the world; golden on Zmap. "On click": the one whose mark you click, as on Blizzard's map. "Nearest": always the one
-- closest to you, by itself; "zone only": the same among those in the zone you are in. One you click is kept until you
-- click it again.
local _, ns = ...
local Geo, QM = ns.Geo, ns.QuestMap

local EVERY = 1        -- seconds between looks for the nearest
local CLOSER = 0.8     -- another quest takes over from this share of the distance on, and only from
local YARDS = 30       -- this much closer on: no to and fro between two
local BY_ITSELF = { nearest = true, zone = true }   -- the choices of "Blizzard: tracking" that need no click

function QM.Tracked()
    local id = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
    return id and id ~= 0 and id or nil
end

--------------------------------------------------------------------------------------------------------------
-- A click on a quest's mark: its details in Zmap's quest log, and with "Blizzard: tracking" on, the game tracks it too;
-- a second click stops that.
-- (AddQuestWatch has Blizzard's objective tracker answer inside the call, as Zmap's code: in a fight its redraw would be
-- refused what it reads, so that waits for the end of it. The game hears of the quest to lead to on its own time.)
--------------------------------------------------------------------------------------------------------------

local toWatch
function QM.Click(id)
    if ns.Opt("gameTracks") ~= "off" and C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
        if QM.Tracked() == id and ns.QuestPanel.Details() == id and ns.char.nearest ~= id then
            C_SuperTrack.SetSuperTrackedQuestID(0)
            ns.QuestPanel.Show(nil)
            return
        end
        toWatch, ns.char.nearest = nil, nil
        if C_QuestLog.GetQuestWatchType(id) == nil then
            if InCombatLockdown() then toWatch = id else ns.QuestPanel.Watch(id) end
        end
        C_SuperTrack.SetSuperTrackedQuestID(id)
    end
    ns.QuestPanel.Show(id)
end
ns.On("PLAYER_REGEN_ENABLED", function()
    if toWatch and C_QuestLog.GetLogIndexForQuestID(toWatch) then ns.QuestPanel.Watch(toWatch) end
    toWatch = nil
end)

--------------------------------------------------------------------------------------------------------------
-- How far a quest is
--------------------------------------------------------------------------------------------------------------

local log             -- the quests of your log; nil: they changed
local spots = {}      -- [questID] = the data's places of it, for the quests the game does not place
local looked = {}     -- [questID] = true: looked at since the log changed

local function Log()
    if log then return log end
    log = {}
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID and info.questID > 0 then log[#log + 1] = info.questID end
    end
    return log
end

-- (worked out again only when an objective of it is done, not with every wolf)
local function Spots(id)
    if not looked[id] then
        looked[id] = true
        local state = C_QuestLog.IsComplete(id) and "done" or ""
        if state == "" then
            for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do state = state .. (o.finished and 1 or 0) end
        end
        if not spots[id] or spots[id].state ~= state then
            spots[id] = QM.Spots(id)
            spots[id].state = state
        end
    end
    return spots[id]
end
ns.On("QUEST_LOG_UPDATE", function() log = nil wipe(looked) end)

-- a quest's place closest to a point of a continent (zone: of that zone alone), and how many yards away it is; nil: none
-- there
local function Closest(id, u, v, instance, zone)
    local best, bd
    for _, p in ipairs(ns.PlacesOf(id) or Spots(id)) do
        if Geo.Instance(p.m) == instance and (not zone or p.m == zone) then
            local d = Geo.Yards(instance, u, v, p.u, p.v)
            if d and (not bd or d < bd) then best, bd = p, d end
        end
    end
    return best, bd
end

-- the same from where you are (the minimap's mark)
function QM.Closest(id)
    local u, v, mapID = Geo.UnitPosition("player")
    if not u then return end
    return Closest(id, u, v, Geo.Instance(mapID), ns.Opt("gameTracks") == "zone" and id == ns.char.nearest and mapID or nil)
end

--------------------------------------------------------------------------------------------------------------
-- The nearest, by itself. ns.char.nearest: the quest Zmap chose. Anything else the game leads you to is yours (a quest
-- you clicked, here or in Blizzard's interface, your waypoint) and is left alone until you let go of it.
--------------------------------------------------------------------------------------------------------------

local function Choose()
    local u, v, mapID = Geo.UnitPosition("player")
    if not u then return end
    local instance, now, only = Geo.Instance(mapID), QM.Tracked(), ns.Opt("trackedOnly")
    local zone = ns.Opt("gameTracks") == "zone" and mapID or nil
    local best, bd, nowAt
    for _, id in ipairs(Log()) do
        if not only or C_QuestLog.GetQuestWatchType(id) ~= nil then
            local _, d = Closest(id, u, v, instance, zone)
            if C_Minimap and C_Minimap.IsInsideQuestBlob and C_Minimap.IsInsideQuestBlob(id) then d = 0 end   -- (in its area)
            if d and id == now then nowAt = d end
            if d and (not bd or d < bd) then best, bd = id, d end
        end
    end
    if nowAt and not (bd < nowAt * CLOSER and nowAt - bd > YARDS) then return now end
    return best
end

-- (not in a fight, in flight or in an instance: there it stays as it is)
local function Follow()
    if not ns.char or not BY_ITSELF[ns.Opt("gameTracks")] or not (C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID) then return end
    if InCombatLockdown() or UnitOnTaxi("player") or IsInInstance() then return end
    local now = QM.Tracked()
    if C_SuperTrack.IsSuperTrackingUserWaypoint() then return end
    if C_SuperTrack.IsSuperTrackingAnything() and not (now and now == ns.char.nearest) then return end
    local id = Choose()
    if id and id ~= now then
        ns.char.nearest = id
        C_SuperTrack.SetSuperTrackedQuestID(id)
    elseif now and not id and ns.Opt("gameTracks") == "zone" then   -- (no quest of yours in this zone)
        ns.char.nearest = nil
        C_SuperTrack.SetSuperTrackedQuestID(0)
    end
end
ns.On("PLAYER_LOGIN", function() C_Timer.NewTicker(EVERY, ns.Guard(Follow)) end)

-- a quest you take is tracked by the game itself when nothing else is (the one Zmap chose may just be handed in): not a
-- choice of yours either
ns.On("QUEST_ACCEPTED", function(a, b)
    local id = b or a
    C_Timer.After(0, function()
        local chosen = ns.char.nearest
        if BY_ITSELF[ns.Opt("gameTracks")] and QM.Tracked() == id and not (chosen and C_QuestLog.GetLogIndexForQuestID(chosen)) then
            ns.char.nearest = id
        end
    end)
end)

-- turned on, it takes over from the quest tracked now; turned off, what it chose goes
ns.On("ZMAP_OPTION", function(key, value)
    if key ~= "gameTracks" then return end
    if BY_ITSELF[value] then
        ns.char.nearest = QM.Tracked()
        Follow()
    elseif ns.char.nearest then
        if QM.Tracked() == ns.char.nearest then C_SuperTrack.SetSuperTrackedQuestID(0) end
        ns.char.nearest = nil
    end
end)
