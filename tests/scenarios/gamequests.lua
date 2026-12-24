-- The group "Quest tracking": the game's own marks and areas ("Blizzard: ...") and the data's ("Zmap: ..."), each with
-- its switch, and a click on a mark that tracks the quest. The game places 33 and 102 (33 on Westfall's list too, as
-- seen from there); 7 only the data knows. The data has 33 in Dun Morogh as well, and 102 in Westfall alone.
local places = { [1429] = { { questID = 33, x = 0.5, y = 0.6 }, { questID = 102, x = 0.45, y = 0.55 } }, [1436] = {} }
C_QuestLog.GetQuestsOnMap = function(mapID) return places[mapID] or {} end
STATE.player.wx, STATE.player.wy = -9460, 62   -- Goldshire
STATE.log = { { header = "Bosque de Elwynn" }, 7, 33, 102 }
STATE.watched, STATE.finished = {}, {}
C_QuestLog.IsComplete = function(id) return STATE.finished[id] == true end
local function Watches() local n = 0 for _ in pairs(STATE.watched) do n = n + 1 end return n end
C_QuestLog.GetNumQuestWatches = Watches
Constants = { QuestWatchConsts = { MAX_QUEST_WATCHES = 25 } }
local AddWatch, RemoveWatch = C_QuestLog.AddQuestWatch, C_QuestLog.RemoveQuestWatch
C_QuestLog.AddQuestWatch = function(id)   -- (the game: silent when it is full; told at once)
    if Watches() >= Constants.QuestWatchConsts.MAX_QUEST_WATCHES then return end
    AddWatch(id)
    EVENT("QUEST_WATCH_LIST_CHANGED", id, true)
end
C_QuestLog.RemoveQuestWatch = function(id) RemoveWatch(id) EVENT("QUEST_WATCH_LIST_CHANGED", id, false) end
local said
OBJECTIVES_WATCH_TOO_MANY = "25 como mucho"
UIErrorsFrame = { AddMessage = function(_, text) said = text end }
local tracked = 0
C_SuperTrack.GetSuperTrackedQuestID = function() return tracked end
C_SuperTrack.SetSuperTrackedQuestID = function(id)
    tracked = id
    C_Timer.After(0, function() EVENT("SUPER_TRACKING_CHANGED") end)   -- (the game tells of it later)
end

START()
local Geo, QM, QP = ZNS.Geo, ZNS.QuestMap, ZNS.QuestPanel
local u, v = Geo.ToWorld(1429, 0.5, 0.6)
do
    local x, y = Geo.ToZone(1436, u, v)
    places[1436][1] = { questID = 33, x = x, y = y }
end
EVENT("QUEST_LOG_UPDATE")
ADVANCE(1)
OPEN()
ZNS.Map.SetView(u * Geo.W, v * Geo.H, 6)
FRAMES(3)

-- what is on the map, by quest
local function List(set)
    local ids = {}
    for id in pairs(set) do ids[#ids + 1] = id end
    table.sort(ids)
    return #ids > 0 and table.concat(ids, " ") or "none"
end
local function Marks() local set = {} for _, p in ipairs(PINS("quests")) do set[p.questID] = true end return List(set) end
local function Data() local set = {} for _, p in ipairs(PINS("objectives")) do set[p.mark.quest] = true end return List(set) end
local function DataIn()   -- (by quest and zone)
    local set, out = {}, {}
    for _, p in ipairs(PINS("objectives")) do set[p.mark.quest .. "@" .. p.mark.m] = true end
    for key in pairs(set) do out[#out + 1] = key end
    table.sort(out)
    return #out > 0 and table.concat(out, " ") or "none"
end
local function DataHandIn(id)
    for _, p in ipairs(PINS("objectives")) do if p.mark.quest == id and p.mark.turnIn then return true end end
    return false
end
local function Mark(id)
    for _, p in ipairs(PINS("quests")) do if p.questID == id then return p end end
end
local function Row(id)
    for _, w in ipairs(ALL_WIDGETS) do
        if w.kind == "Button" and w.quest == id and w:IsVisible() then return w end
    end
end
local frames, drawn = {}, 0
local function Areas(strong)   -- the areas the game was told to draw, the faint ones or those that stand out
    local out = {}
    for _, f in ipairs(frames) do
        if f:IsVisible() and (strong == nil or (f.fill == 128) == strong) then
            for _, id in ipairs(f.blobs) do out[#out + 1] = strong == nil and id or id .. "@" .. f.map end
        end
    end
    table.sort(out, function(a, b) return tonumber(tostring(a):match("%d+")) < tonumber(tostring(b):match("%d+")) end)
    return #out > 0 and table.concat(out, " ") or "none"
end
local function Set(key, on) ZNS.SetOpt(key, on) FRAMES(2) end

-- the group, in the layers panel
local function Rows()
    local out = {}
    for _, w in ipairs(ALL_WIDGETS) do
        if w.kind == "Button" and w.layer and w.layer.group == "LAYER_GROUP_TRACKING" and w:IsVisible() then
            out[#out + 1] = (w.points.TOPLEFT.x > 0 and "  " or "") .. w.text:GetText()
        end
    end
    return table.concat(out, " | ")
end
local function RowOf(key)
    for _, w in ipairs(ALL_WIDGETS) do if w.kind == "Button" and w.layer and w.layer[1] == key then return w end end
end
OUT("rows: " .. Rows())
Set("quests", false)
local noGame = RowOf("dataGaps"):IsVisible()
Set("quests", true)
Set("dataMarks", "off")
local noData = RowOf("dataGaps"):IsVisible()
Set("dataMarks", "areas")
OUT(("rows without the game's marks: gaps offered %s; without the data's: %s; with both: %s"):format(tostring(noGame),
    tostring(noData), tostring(RowOf("dataGaps"):IsVisible())))
OUT("its tooltip: " .. HOVER(RowOf("dataMarks")))
do   -- (a click steps through its choices; the row says which, greyed when off)
    local row, steps = RowOf("dataMarks"), {}
    for i = 1, 3 do
        row:Click("LeftButton")
        FRAMES(1)
        steps[i] = ("%s %s %s"):format(ZNS.Opt("dataMarks"), row.text:GetText(), row.icon.alpha == 1 and "lit" or "grey")
    end
    OUT("clicks: " .. table.concat(steps, " | "))
end

-- the settings of 1.7.13 and before: "objectives" and, as areas or as dots, "objectiveAreas"
local function From(objectives, areas, now)
    ZNS.db.opt.objectives, ZNS.db.opt.objectiveAreas, ZNS.db.opt.dataMarks = objectives, areas, now or "areas"
    EVENT("ZMAP_DB")
    return ZNS.Opt("dataMarks")
end
OUT(("from 1.7.13: %s %s %s; kept as it is %s"):format(From(true, true), From(true, false), From(false, true), From(nil, nil, "dots")))
From(nil, nil, "areas")

-- at first: the game's marks and the data's areas; a click opens the details, nothing else
QP.Toggle(true)
FRAMES(2)
local n33 = 0
for _, p in ipairs(PINS("quests")) do if p.questID == 33 then n33 = n33 + 1 end end
OUT(("at first: marks %s, one for 33 %s; areas %s; data %s"):format(Marks(), tostring(n33 == 1), Areas(), Data()))
-- its number is the quest's level in the colour of how hard it is, as in the log (the game's level before the data's)
local function Number(id)
    local num = Mark(id).num
    return ("%s %.2f %.2f %.2f"):format(num:GetText(), num.textColor[1], num.textColor[2], num.textColor[3])
end
do
    local GetInfo, mine, data = C_QuestLog.GetInfo, STATE.player.level, ZNS.QUESTS[102]
    local levels, tagged = { [33] = 38 }, nil
    C_QuestLog.GetInfo = function(i)
        local info = GetInfo(i)
        if info and info.questID then info.level = levels[info.questID] or 0 end
        return info
    end
    C_QuestLog.GetQuestTagInfo = function(id) return id == 33 and { tagName = "Élite" } or nil end
    STATE.player.level = 60
    EVENT("QUEST_LOG_UPDATE")
    ADVANCE(1)
    local low, own, says = Number(33), Number(102), HOVER(Mark(33))
    levels[33] = 63
    ZNS.QUESTS[102] = nil
    EVENT("QUEST_LOG_UPDATE")
    ADVANCE(1)
    OUT(("levels at 60: 33 is %s, then %s; 102 (the data's %d) is %s, unknown %s; says %s"):format(low, Number(33), data[2], own,
        Number(102), says:match("^(.-) / ")))
    ZNS.QUESTS[102], C_QuestLog.GetInfo, C_QuestLog.GetQuestTagInfo, STATE.player.level = data, GetInfo, nil, mine
    EVENT("QUEST_LOG_UPDATE")
    ADVANCE(1)
end
Mark(33):Click("LeftButton")
OUT(("a click: details %s, tracked %s, watched %s"):format(tostring(QP.Details()), tracked, tostring(STATE.watched[33])))
QP.Show(nil)
ZNS.Map.SetView(u * Geo.W, v * Geo.H, 6)
FRAMES(3)

-- a client without the frame that draws the areas: the marks alone
local stub = CreateFrame
CreateFrame = function(kind, ...)
    if kind == "QuestPOIFrame" then error("Unknown frame type") end
    return stub(kind, ...)
end
Set("gameAreas", true)
OUT(("no such frame: areas %s, no error %s"):format(Areas(), tostring(#STATE.errors == 0)))
Set("gameAreas", false)

-- the game's areas: every quest's faintly; the one pointed at, in the log or on the map, stands out. 102 is a small
-- circle round its mark, 33 a big one
CreateFrame = function(kind, ...)
    local f = stub(kind, ...)
    if kind == "QuestPOIFrame" then
        frames[#frames + 1] = f
        f.blobs = {}
        function f:SetFillAlpha(a) self.fill = a end
        function f:SetMapID(id) self.map = id end
        function f:DrawNone() self.blobs = {} end
        function f:DrawBlob(id, on) assert(on) drawn = drawn + 1 self.blobs[#self.blobs + 1] = id end
        function f:UpdateMouseOverTooltip(x, y)
            for _, id in ipairs(self.blobs) do
                local r = ({ [33] = 0.04, [102] = 0.03 })[id]
                for _, q in ipairs(r and places[self.map] or {}) do
                    if q.questID == id and (q.x - x) ^ 2 + (q.y - y) ^ 2 < r * r then return id, 1 end
                end
            end
        end
    end
    return f
end
Set("gameAreas", true)
local function Enter(w) w.scripts.OnEnter(w) end
local function Leave(w) w.scripts.OnLeave(w) end
local faint, none = Areas(false), Areas(true)
Enter(Row(33))
local rowFaint, rowStrong, dim = Areas(false), Areas(true), Mark(33).alpha == 1 and Mark(102).alpha < 1
for _, p in ipairs(PINS("objectives")) do if (p.mark.quest == 33) ~= (p.alpha == 1) then dim = false end end
local over, under
for _, f in ipairs(frames) do
    if f:IsVisible() and f.fill == 128 then
        local l, r, t, b = Geo.Rect(1429)
        local p = f.points.TOPLEFT
        over = math.abs(p.x - l * Geo.W) < 1e-6 and math.abs(p.y + t * Geo.H) < 1e-6 and math.abs(f.w - (r - l) * Geo.W) < 1e-6
            and math.abs(f.h - (b - t) * Geo.H) < 1e-6 and p.rel == ZNS.Map.Canvas()
        under = f:GetFrameLevel() < Mark(33):GetParent():GetFrameLevel()
    end
end
Leave(Row(33))
Enter(Mark(33))
local byMark = Areas(true)
Leave(Mark(33))
OUT(("areas: faint %s, strong %s; its row: faint %s, strong %s, others dim %s; its mark: strong %s; left: strong %s"):format(faint,
    none, rowFaint, rowStrong, tostring(dim), byMark, Areas(true)))
OUT(("over the zone: %s, under the marks %s"):format(tostring(over), tostring(under)))
-- the mouse in an area (beside its mark), then out of it
local vp = VIEWPORT()
vp.IsMouseMotionFocus = function() return true end
CURSOR_AT(Geo.ToWorld(1429, 0.52, 0.62))
FRAMES(5)
local inside, says = Areas(true), table.concat(STATE.tooltip, " / ")
CURSOR_AT(Geo.ToWorld(1429, 0.6, 0.7))
local hidden = false
local Hide = GameTooltip.Hide
function GameTooltip:Hide() hidden = true Hide(self) end
FRAMES(5)
GameTooltip.Hide = Hide
OUT(("in an area: strong %s, says %s; out of it: strong %s, gone %s"):format(inside, says, Areas(true), tostring(hidden)))
vp.IsMouseMotionFocus = function() return false end

-- the quest the game leads you to stands out by itself, zoomed too; the one whose details are open as well
tracked = 33
EVENT("SUPER_TRACKING_CHANGED")
local GOLD = "UI-QuestPoi-QuestNumber-SuperTracked"
local led, golden, before = Areas(true), Mark(33).icon.atlas == GOLD, drawn
WHEEL(u, v, 1, 3)
local again = drawn > before
QP.Show(102)
ZNS.Map.SetView(u * Geo.W, v * Geo.H, 6)
FRAMES(3)
local details = Areas(true)
QP.Show(nil)
FRAMES(3)
OUT(("led to 33: strong %s, golden %s; zoomed: drawn again %s; details of 102: strong %s; back: strong %s"):format(led,
    tostring(golden), tostring(again), details, Areas(true)))
tracked = 0
EVENT("SUPER_TRACKING_CHANGED")

-- the game's marks off: its areas stay, and the data has the hand-in of a quest that is ready
STATE.finished[102] = true
EVENT("QUEST_LOG_UPDATE")
ADVANCE(1)
Set("quests", false)
local marksOff, areasOn, handIn = Marks(), Areas(), DataHandIn(102)
Set("quests", true)
OUT(("marks off: marks %s, areas still %s, data's hand-in %s; on again: data's hand-in %s"):format(marksOff, areasOn,
    tostring(handIn), tostring(DataHandIn(102))))
STATE.finished[102] = nil
STATE.log = { { header = "Bosque de Elwynn" }, 7, 33 }
EVENT("QUEST_LOG_UPDATE")
ADVANCE(1)

-- the data's marks only in the zones where the game has none for the quest
Set("dataGaps", true)
local lacking = DataIn()
Set("dataGaps", false)
OUT(("only what blizzard lacks: %s; all: %s"):format(lacking, DataIn()))

-- only the tracked ones, whoever's the mark; the quest the game leads to is shown too
STATE.log = { { header = "Bosque de Elwynn" }, 7, 33, 102 }
EVENT("QUEST_LOG_UPDATE")
ADVANCE(1)
Set("trackedOnly", true)
C_QuestLog.AddQuestWatch(102)
ADVANCE(1)
FRAMES(2)
local onlyMarks, onlyAreas, onlyData = Marks(), Areas(), Data()
tracked = 33
EVENT("SUPER_TRACKING_CHANGED")
ADVANCE(1)
OUT(("only tracked: marks %s, areas %s, data %s; the quest led to as well: marks %s"):format(onlyMarks, onlyAreas,
    onlyData == "102" and "none" or onlyData, Marks()))
tracked = 0
EVENT("SUPER_TRACKING_CHANGED")
Set("trackedOnly", false)
C_QuestLog.RemoveQuestWatch(102)
ADVANCE(1)

-- a click on a mark tracks the quest, as on Blizzard's map, and its details open; another click stops it
Set("gameTracks", "click")
local function Gold(id) return tostring(Mark(id).icon.atlas == GOLD) .. "/" .. tostring(Row(id) ~= nil and Row(id).poi.atlas == GOLD) end
local hint = HOVER(Mark(33)):find(ZNS.L.QUEST_HINT_TRACK, 1, true) ~= nil
Mark(33):Click("LeftButton")
FRAMES(2)
local click = ("tracked %d, watched %s, details %s"):format(tracked, tostring(STATE.watched[33]), tostring(QP.Details()))
QP.Show(nil)
FRAMES(2)
local gold = Gold(33)
QP.Show(33)
Mark(33):Click("LeftButton")
FRAMES(2)
OUT(("click to track: hint %s, %s, golden on the map and in the log %s; again: tracked %d, watched %s, details %s, golden %s")
    :format(tostring(hint), click, gold, tracked, tostring(STATE.watched[33]), tostring(QP.Details()), Gold(33)))
-- the list of the tracked ones full: the game's message, and the game leads there all the same
local vermin
for _, p in ipairs(PINS("objectives")) do if p.mark.quest == 7 then vermin = p end end
Constants.QuestWatchConsts.MAX_QUEST_WATCHES = 1
vermin:Click("LeftButton")
FRAMES(2)
OUT(("list full: said %s, watched %s, led there %d"):format(tostring(said == OBJECTIVES_WATCH_TOO_MANY),
    tostring(STATE.watched[7]), tracked))
Constants.QuestWatchConsts.MAX_QUEST_WATCHES = 25
QP.Show(nil)
ZNS.Map.SetView(u * Geo.W, v * Geo.H, 6)
FRAMES(3)
-- in a fight it is tracked at once, and on the list of the tracked ones after it
STATE.combat = true
Mark(102):Click("LeftButton")
local inFight = ("tracked %d, watched %s"):format(tracked, tostring(STATE.watched[102]))
STATE.combat = false
EVENT("PLAYER_REGEN_ENABLED")
OUT(("in a fight: %s; after it: watched %s"):format(inFight, tostring(STATE.watched[102])))
QP.Show(nil)

-- the minimap: the game's own arrow for a quest it places; for one it does not, a golden mark, with Zmap's own pins there
-- on or off
ZNS.SetOpt("minimapQuests", false)
local function OnMinimap(id)
    tracked = id
    ZNS.MinimapPins.Update()
    local n = 0
    for _, w in ipairs(ALL_WIDGETS) do
        if w.kind == "Frame" and w.parent == ZmapMinimapPins and w.shown and w.icon and w.icon.atlas == GOLD then n = n + 1 end
    end
    return n
end
local placed, unplaced = OnMinimap(33), OnMinimap(7)
ZNS.SetOpt("minimapPins", false)
local pinsOff = OnMinimap(7)
OUT(("minimap: placed by the game %d, not placed %d, with its pins off %d, none tracked %d"):format(placed, unplaced, pinsOff,
    OnMinimap(0)))
ZNS.SetOpt("minimapPins", true)

-- the arrow and the search lead to what the map shows
local function Where() local m = QM.Next(33) return m.x == 0.5 and m.y == 0.6 and "the game's" or "data" end
local function Found()
    for _, e in ipairs(ZNS.Search.Find("Wolves Across") or {}) do if e.spawns then return #e.spawns end end
    return 0
end
local shown, manyFound = Where(), Found()
Set("dataMarks", "off")
OUT(("go there: data shown -> %s, only the game's -> %s; search %d -> %d"):format(shown, Where(), manyFound, Found()))
Set("dataMarks", "areas")
do   -- (with only what Blizzard lacks: the game's, and the data's elsewhere, whichever is nearer)
    Set("dataGaps", true)
    local here, x, y = Where(), STATE.player.wx, STATE.player.wy
    STATE.player.wx, STATE.player.wy = Geo.ToYards(0, Geo.ToWorld(1426, 0.5, 0.5))
    local found = Found()   -- (the data's spawns where the game shows none: fewer than all of them, more than one)
    OUT(("only what it lacks: in Elwynn -> %s, in Dun Morogh -> %s there; search fewer %s"):format(here,
        QM.Next(33).m == 1426 and "data" or "the game's", tostring(found > 1 and found < manyFound)))
    STATE.player.wx, STATE.player.wy = x, y
    Set("dataGaps", false)
end

-- the server tells later where a quest is
Set("dataGaps", true)
places[1429][3] = { questID = 7, x = 0.48, y = 0.4 }
EVENT("QUEST_POI_UPDATE")
ADVANCE(1)
FRAMES(2)
OUT("the game learns of 7: data " .. DataIn())
OUT(("areas counted: %d of %d"):format(select(2, ZNS.CountAreas()), (ZNS.CountAreas())))
OUT("errors " .. #STATE.errors)
