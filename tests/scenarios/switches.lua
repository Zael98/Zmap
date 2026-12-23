-- Every combination of the group "Quest tracking"'s switches: what each shows, by itself and whatever the others are, and
-- no switch the panel offers that changes nothing. The log: A placed by the game and tracked, B placed and not tracked,
-- C placed and ready to hand in, D and E only in the data, D tracked.
local A, B, C, D, E = 33, 61, 60, 7, 47
local places = { { questID = A, x = 0.5, y = 0.6 }, { questID = B, x = 0.4, y = 0.5 }, { questID = C, x = 0.45, y = 0.65 } }
C_QuestLog.GetQuestsOnMap = function(mapID) return mapID == 1429 and places or {} end
STATE.player.wx, STATE.player.wy = -9460, 62
STATE.log = { { header = "Bosque de Elwynn" }, A, B, C, D, E }
STATE.watched = { [A] = true, [C] = true, [D] = true }
C_QuestLog.IsComplete = function(id) return id == C end
C_SuperTrack.GetSuperTrackedQuestID = function() return 0 end
local stub, frames = CreateFrame, {}
CreateFrame = function(kind, ...)
    local f = stub(kind, ...)
    if kind == "QuestPOIFrame" then
        frames[#frames + 1] = f
        f.blobs = {}
        function f:DrawNone() self.blobs = {} end
        function f:DrawBlob(id) self.blobs[#self.blobs + 1] = id end
        function f:UpdateMouseOverTooltip() end
    end
    return f
end
START()
-- (the data's places of these five, set here so that the test does not hang on the data)
local Q = ZNS.QUESTS
for i, id in ipairs({ A, B, C, D, E }) do
    Q[id] = Q[id] or Q[A]
    local q = {}
    for k, val in pairs(Q[id]) do q[k] = val end
    q[10], q[11], q[17], q[18], q[21] = {}, {}, {}, {}, {}
    q[8], q[9] = { 240 }, {}
    q[10] = { 900000 + i }
    ZNS.NPCS[900000 + i] = { "Bicho " .. i, "", 0, "", "5", 0, 1429, { 400 + 20 * i, 500, 402 + 20 * i, 502 } }
    Q[id] = q
end
EVENT("QUEST_LOG_UPDATE")
ADVANCE(1)
OPEN()
local u, v = ZNS.Geo.ToWorld(1429, 0.46, 0.57)
ZNS.Map.SetView(u * ZNS.Geo.W, v * ZNS.Geo.H, 6)
FRAMES(3)

local KEYS = { "quests", "gameAreas", "gameTracks", "dataMarks", "dataGaps", "trackedOnly" }
local MARKS = { "areas", "dots", "off" }
local function Snapshot()
    local out = { game = {}, areas = {}, outlined = {}, dots = {}, handIn = {} }
    for _, p in ipairs(PINS("quests")) do out.game[p.questID] = true end
    for _, f in ipairs(frames) do if f:IsVisible() then for _, id in ipairs(f.blobs) do out.areas[id] = true end end end
    local count = {}
    for _, p in ipairs(PINS("objectives")) do
        if p.mark.turnIn then out.handIn[p.mark.quest] = true else count[p.mark.quest] = (count[p.mark.quest] or 0) + 1 end
    end
    -- (two spawns: an area is one mark in its middle, dots are two)
    for id, n in pairs(count) do (n == 1 and out.outlined or out.dots)[id] = true end
    local edges = ZNS.QuestMap.AreasShown()
    if (edges > 0) ~= (next(out.outlined) ~= nil) then out.outlined.wrong = true end
    return out
end
local function Text(snap)
    local parts = {}
    for _, kind in ipairs({ "game", "areas", "outlined", "dots", "handIn" }) do
        local ids = {}
        for id in pairs(snap[kind]) do ids[#ids + 1] = tostring(id) end
        table.sort(ids)
        parts[#parts + 1] = kind .. " " .. table.concat(ids, ",")
    end
    return table.concat(parts, "; ")
end
-- what each switch promises, written out by itself
local PLACED, TRACKED = { [A] = true, [B] = true, [C] = true }, STATE.watched
local function Expected(on)
    local out = { game = {}, areas = {}, outlined = {}, dots = {}, handIn = {} }
    for _, id in ipairs({ A, B, C, D, E }) do
        if TRACKED[id] or not on.trackedOnly then
            if on.quests and PLACED[id] then out.game[id] = true end
            if on.gameAreas and PLACED[id] then out.areas[id] = true end
            if id == C then
                if on.dataMarks ~= "off" and not on.quests then out.handIn[id] = true end
            elseif not (on.dataGaps and on.quests and PLACED[id]) then
                if on.dataMarks == "areas" then out.outlined[id] = true end
                if on.dataMarks == "dots" then out.dots[id] = true end
            end
        end
    end
    return out
end
local function Offered(key)
    for _, w in ipairs(ALL_WIDGETS) do if w.kind == "Button" and w.layer and w.layer[1] == key then return w:IsVisible() end end
end
local function Name(on)
    local parts = {}
    for i, key in ipairs(KEYS) do parts[i] = tostring(on[key]) end
    return table.concat(parts, " ")
end
-- (in an order that jumps about, so that each is reached from others than its neighbours)
local wrong, seen = 0, {}
for i = 0, 95 do
    local n, on = i * 35 % 96, {}
    on.dataMarks = MARKS[n % 3 + 1]
    n = math.floor(n / 3)
    for _, key in ipairs(KEYS) do
        if key ~= "dataMarks" then
            on[key] = n % 2 == 1
            if key == "gameTracks" then on[key] = on[key] and "click" or "off" end
            n = math.floor(n / 2)
        end
    end
    for _, key in ipairs(KEYS) do if ZNS.Opt(key) ~= on[key] then ZNS.SetOpt(key, on[key]) end end
    FRAMES(1)
    local got, want = Text(Snapshot()), Text(Expected(on))
    seen[Name(on)] = { got, on, Offered("dataGaps") }
    if got ~= want then
        wrong = wrong + 1
        if wrong <= 3 then OUT(("wrong at %s: got %s; expected %s"):format(Name(on), got, want)) end
    end
end
local count = 0
for _ in pairs(seen) do count = count + 1 end
OUT(("combinations: %d, shown wrong %d"):format(count, wrong))
-- (gameTracks changes what a click does, not what is shown; "only tracked" has something to thin out only with any on)
local dead = {}
for _, s in pairs(seen) do
    local on = s[2]
    for _, key in ipairs(KEYS) do
        local offered = key ~= "gameTracks" and (key ~= "dataGaps" or s[3])
            and (key ~= "trackedOnly" or on.quests or on.gameAreas or on.dataMarks ~= "off")
        for _, other in ipairs(key == "dataMarks" and MARKS or { not on[key] }) do
            if offered and other ~= on[key] then
                local changed = setmetatable({ [key] = other }, { __index = on })
                if seen[Name(changed)][1] == s[1] then dead[key] = (dead[key] or 0) + 1 end
            end
        end
    end
end
local list = {}
for key, n in pairs(dead) do list[#list + 1] = key .. " x" .. n end
OUT("switches that change nothing: " .. (#list > 0 and table.concat(list, ", ") or "none"))
OUT("errors " .. #STATE.errors)
