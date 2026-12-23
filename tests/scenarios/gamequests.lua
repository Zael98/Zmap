-- "Blizzard's quest locations": the quests the game places keep only its mark and its area (a QuestPOIFrame over the
-- zone), the others the data's marks. Quest 33 is on Elwynn's list and, seen from beside it, on Westfall's.
local places = { [1429] = { { questID = 33, x = 0.5, y = 0.6 } }, [1436] = {} }
C_QuestLog.GetQuestsOnMap = function(mapID) return places[mapID] or {} end
STATE.player.wx, STATE.player.wy = -9460, 62   -- Goldshire
STATE.log = { { header = "Bosque de Elwynn" }, 7, 33, 102 }
STATE.finished = { [102] = false }
C_QuestLog.IsComplete = function(id) return STATE.finished[id] == true end
STATE.watched = {}
local tracked = 0
C_SuperTrack.GetSuperTrackedQuestID = function() return tracked end
C_SuperTrack.SetSuperTrackedQuestID = function(id)
    tracked = id
    C_Timer.After(0, function() EVENT("SUPER_TRACKING_CHANGED") end)   -- (the game tells of it later)
end

START()
local Geo, QM, QP = ZNS.Geo, ZNS.QuestMap, ZNS.QuestPanel
local u, v = Geo.ToWorld(1429, 0.5, 0.6)
do   -- (Westfall's list tells the same place, in its own coordinates)
    local x, y = Geo.ToZone(1436, u, v)
    places[1436][1] = { questID = 33, x = x, y = y }
end
EVENT("QUEST_LOG_UPDATE")
ADVANCE(1)
OPEN()
ZNS.Map.SetView(u * Geo.W, v * Geo.H, 6)
FRAMES(3)

local function FromData(id)
    for _, p in ipairs(PINS("objectives")) do if p.mark.quest == id then return true end end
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
local function Same(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end
local frames, drawn = {}, 0
local function Areas()   -- what the game was told to draw: "quest on map, ..."
    local out = {}
    for _, f in ipairs(frames) do
        if f:IsVisible() then for _, id in ipairs(f.blobs) do out[#out + 1] = id .. " on " .. f.map end end
    end
    table.sort(out, function(a, b) return tonumber(a:match("%d+")) < tonumber(b:match("%d+")) end)
    return #out > 0 and table.concat(out, ", ") or "none"
end

OUT(("off: pins %d, white %s, wolves from the data %s, vermin from the data %s, areas %d"):format(#PINS("quests"),
    tostring(Same(Mark(33).num.textColor, { 1, 1, 1 })), tostring(FromData(33)), tostring(FromData(7)), #frames))

Mark(33):Click("LeftButton")
OUT(("off, a click: details %s, tracked %s, watched %s"):format(tostring(QP.Details()), tracked, tostring(STATE.watched[33])))
QP.Show(nil)

-- a client without that kind of frame: the marks all the same
ZNS.SetOpt("gameQuests", true)
QP.Toggle(true)
FRAMES(3)
OUT(("on: pins %d in %d, its colour %s, wolves from the data %s, vermin from the data %s"):format(#PINS("quests"),
    Mark(33).mapID, tostring(Same(Mark(33).num.textColor, QM.Color(33))), tostring(FromData(33)), tostring(FromData(7))))
local stub, asked = CreateFrame, 0
CreateFrame = function(kind, ...)
    if kind == "QuestPOIFrame" then asked = asked + 1 error("Unknown frame type") end
    return stub(kind, ...)
end
HOVER(Mark(33))
OUT("without that kind of frame: no area, no error " .. tostring(asked > 0 and #STATE.errors == 0))

-- from here on the client has it
CreateFrame = function(kind, ...)
    local f = stub(kind, ...)
    if kind == "QuestPOIFrame" then
        frames[#frames + 1] = f
        f.blobs = {}
        function f:SetMapID(id) self.map = id end
        function f:DrawNone() self.blobs = {} end
        function f:DrawBlob(id, on) assert(on) drawn = drawn + 1 self.blobs[#self.blobs + 1] = id end
    end
    return f
end

local function Enter(w) w.scripts.OnEnter(w) end
local function Leave(w) w.scripts.OnLeave(w) end
local first = Areas()
Enter(Row(33))
local byRow, over, dim, marks = Areas(), false, true, 0
do
    local f = frames[1]
    local l, r, t, b = Geo.Rect(1429)
    local p = f.points.TOPLEFT
    over = math.abs(p.x - l * Geo.W) < 1e-6 and math.abs(p.y + t * Geo.H) < 1e-6 and math.abs(f.w - (r - l) * Geo.W) < 1e-6
        and math.abs(f.h - (b - t) * Geo.H) < 1e-6 and p.rel == ZNS.Map.Canvas()
    if Mark(33).alpha == 1 then marks = 1 end
    for _, p2 in ipairs(PINS("objectives")) do if p2.alpha == 1 then dim = false end end
end
local under = frames[1]:GetFrameLevel() < Mark(33):GetParent():GetFrameLevel()
Leave(Row(33))
local rowLeft = Areas()
Enter(Mark(33))
local byMark = Areas()
Leave(Mark(33))
OUT(("nothing pointed at: areas %s; its row: %s; left: %s; its mark: %s; left: %s"):format(first, byRow, rowLeft, byMark, Areas()))
OUT(("over the zone: %s, under the marks %s; its row: mark %d, the other's marks dim %s"):format(tostring(over),
    tostring(under), marks, tostring(dim)))

-- the quest the game tracks keeps its area, drawn again as the map zooms; another pointed at has its own too
places[1429][2] = { questID = 102, x = 0.45, y = 0.55 }
EVENT("QUEST_POI_UPDATE")
ADVANCE(1)
tracked = 33
EVENT("SUPER_TRACKING_CHANGED")
local track, before = Areas(), drawn
WHEEL(u, v, 1, 3)
local again = drawn > before
Enter(Row(102))
OUT(("tracked: %s; zoomed: drawn again %s; and another pointed at: %s"):format(track, tostring(again), Areas()))
Leave(Row(102))
QP.Show(102)
FRAMES(3)
local details = Areas()
QP.Show(nil)
FRAMES(3)
OUT(("details of 102: %s; back: %s"):format(details, Areas()))

-- a click on a mark: the game tracks the quest, as on Blizzard's map, and its details open; another click stops it
tracked = 0
EVENT("SUPER_TRACKING_CHANGED")
FRAMES(2)
local GOLD = "UI-QuestPoi-QuestNumber-SuperTracked"
local function Gold(id) return tostring(Mark(id).icon.atlas == GOLD) .. "/" .. tostring(Row(id) ~= nil and Row(id).poi.atlas == GOLD) end
local hint = HOVER(Mark(33)):find(ZNS.L.QUEST_HINT_TRACK, 1, true) ~= nil
Mark(33):Click("LeftButton")
FRAMES(2)
local click = ("tracked %d, watched %s, details %s"):format(tracked, tostring(STATE.watched[33]), tostring(QP.Details()))
QP.Show(nil)
FRAMES(2)
local gold, other = Gold(33), Gold(102)
QP.Show(33)
Mark(33):Click("LeftButton")
FRAMES(2)
OUT(("a click: hint %s, %s; golden on the map and in the log %s, the other %s; again: tracked %d, watched %s, details %s, golden %s")
    :format(tostring(hint), click, gold, other, tracked, tostring(STATE.watched[33]), tostring(QP.Details()), Gold(33)))
-- in a fight it is tracked at once, and on the list of the tracked ones after it
STATE.combat = true
Mark(102):Click("LeftButton")
local inFight = ("tracked %d, watched %s"):format(tracked, tostring(STATE.watched[102]))
STATE.combat = false
EVENT("PLAYER_REGEN_ENABLED")
OUT(("in a fight: %s; after it: watched %s"):format(inFight, tostring(STATE.watched[102])))
QP.Show(nil)

-- the minimap: the game's own arrow for a quest it places; for one it does not, a golden mark (Questie's there: Zmap's
-- own quests on the minimap off)
ZNS.SetOpt("minimapQuests", false)
local function OnMinimap()
    ZNS.MinimapPins.Update()
    local n = 0
    for _, w in ipairs(ALL_WIDGETS) do
        if w.kind == "Frame" and w.parent == ZmapMinimapPins and w.shown and w.icon and w.icon.atlas == GOLD then n = n + 1 end
    end
    return n
end
local placed = OnMinimap()
local vermin
for _, p in ipairs(PINS("objectives")) do if p.mark.quest == 7 then vermin = p end end
vermin:Click("LeftButton")
FRAMES(2)
local unplaced = tracked == 7 and OnMinimap()
C_SuperTrack.SetSuperTrackedQuestID(0)
FRAMES(2)
OUT(("minimap: placed by the game %d, not placed %s, none tracked %d"):format(placed, tostring(unplaced), OnMinimap()))
QP.Show(nil)
ZNS.Map.SetView(u * Geo.W, v * Geo.H, 6)
FRAMES(3)

-- the arrow and the search go to the game's place; a quest that is ready has the game's hand-in only
local n = QM.Next(33)
local found
for _, e in ipairs(ZNS.Search.Find("Wolves Across") or {}) do if e.kind == "quest" or e.spawns then found = found or e end end
STATE.finished[33] = true
EVENT("QUEST_LOG_UPDATE")
ADVANCE(1)
FRAMES(2)
local handIn = 0
for _, p in ipairs(PINS("objectives")) do if p.mark.quest == 33 then handIn = handIn + 1 end end
OUT(("go there: to the game's place %s, search too %s; ready: hand-in marks of the data %d"):format(
    tostring(n.m == 1429 and n.x == 0.5 and n.y == 0.6),
    tostring(found ~= nil and #found.spawns == 1 and found.spawns[1][2] == 0.5), handIn))
STATE.finished[33] = false

-- the server tells later where a quest is
places[1429][3] = { questID = 7, x = 0.48, y = 0.4 }
EVENT("QUEST_POI_UPDATE")
ADVANCE(1)
FRAMES(2)
OUT("the game learns of vermin: its marks from the data " .. tostring(FromData(7)))

-- without the game's own marks (the layer "Quests" off) or the option, the data's again
ZNS.SetOpt("quests", false)
EVENT("QUEST_LOG_UPDATE")
ADVANCE(1)
FRAMES(2)
local layerOff, dataBack = Areas(), FromData(33)
ZNS.SetOpt("quests", true)
ZNS.SetOpt("gameQuests", false)
EVENT("QUEST_LOG_UPDATE")
ADVANCE(1)
FRAMES(2)
OUT(("quests layer off: areas %s, wolves from the data %s; off: areas %s, wolves from the data %s"):format(layerOff,
    tostring(dataBack), Areas(), tostring(FromData(33))))
OUT("errors " .. #STATE.errors)
