-- "Blizzard: tracking: nearest" and "zone only": the game leads you to the quest closest to you, by itself. A and B are
-- placed by the game, D only by the data; nothing else you have the game lead you to is touched.
local A, B, D = 33, 102, 7
local places = { { questID = A, x = 0.40, y = 0.60 }, { questID = B, x = 0.60, y = 0.60 } }
local westfall = {}
C_QuestLog.GetQuestsOnMap = function(mapID) return mapID == 1429 and places or mapID == 1436 and westfall or {} end
C_QuestLog.IsComplete = function() return false end
STATE.log = { { header = "Bosque de Elwynn" }, A, B }
STATE.watched = { [B] = true }
local watches = 0
local Add = C_QuestLog.AddQuestWatch
C_QuestLog.AddQuestWatch = function(id) watches = watches + 1 Add(id) end
local tracked, waypoint, changes = 0, false, 0
C_SuperTrack.GetSuperTrackedQuestID = function() return tracked ~= 0 and tracked or nil end
C_SuperTrack.IsSuperTrackingUserWaypoint = function() return waypoint end
C_SuperTrack.IsSuperTrackingAnything = function() return waypoint or tracked ~= 0 end
local function Lead(id)   -- (the game's: Zmap's and Blizzard's own interface use it)
    if id ~= tracked then changes = changes + 1 end
    tracked, waypoint = id, false
    C_Timer.After(0, function() EVENT("SUPER_TRACKING_CHANGED") end)
end
C_SuperTrack.SetSuperTrackedQuestID = Lead
local inside = {}
C_Minimap.IsInsideQuestBlob = function(id) return inside[id] == true end
local Geo = ZNS.Geo
-- you stand at a point of Elwynn (x, y of its map)
local function Stand(x, y, seconds)
    local u, v = Geo.ToWorld(1429, x, y)
    STATE.player.wx, STATE.player.wy = Geo.ToYards(0, u, v)
    ADVANCE(seconds or 2)
end
local NAMES = { [A] = "A", [B] = "B", [D] = "D", [0] = "none" }
local function Led() return NAMES[tracked] end

START()
Stand(0.42, 0.6)
local off = Led()
ZNS.SetOpt("gameTracks", "click")
ADVANCE(3)
local click = Led()
ZNS.SetOpt("gameTracks", "nearest")
local at = Led()
Stand(0.58, 0.6)
OUT(("off: %s; on click: %s; nearest: %s at once, then %s; put on the list %d"):format(off, click, at, Led(), watches))

-- no to and fro between the two: only once the other is clearly closer
Stand(0.42, 0.6)
changes = 0
for i = 1, 20 do Stand(0.50 + (i % 2 == 0 and 0.004 or -0.004), 0.6) end
local middle = changes
Stand(0.505, 0.6)
local little = Led()
Stand(0.53, 0.6)
OUT(("in the middle: changed %d times; a little closer to B: %s; clearly: %s"):format(middle, little, Led()))

-- two side by side (some 35 yards apart): a few steps change nothing
Stand(0.40, 0.6)
places[2].x = 0.41
EVENT("QUEST_LOG_UPDATE")
Stand(0.4085, 0.6)
OUT(("side by side, a few steps to B: %s"):format(Led()))
places[2].x = 0.60
EVENT("QUEST_LOG_UPDATE")
Stand(0.53, 0.6)

-- in a quest's area it is that one, however far its mark
inside[A] = true
ADVANCE(2)
local area = Led()
inside[A] = nil
ADVANCE(2)
OUT(("in A's area, closer to B's mark: %s; out of it: %s"):format(area, Led()))

-- one the game does not place, from the data, and marked on the minimap (the game's arrow does not know it)
STATE.log = { { header = "Bosque de Elwynn" }, A, B, D }
EVENT("QUEST_LOG_UPDATE")
local spot = ZNS.QuestMap.Spots(D)[1]
Stand(spot.x + 0.001, spot.y, 3)
ZNS.MinimapPins.Update()
local gold = 0
for _, w in ipairs(ALL_WIDGETS) do
    if w.kind == "Frame" and w.parent == ZmapMinimapPins and w.shown and w.icon
        and w.icon.atlas == "UI-QuestPoi-QuestNumber-SuperTracked" then gold = gold + 1 end
end
OUT(("by the data's place: %s, marked on the minimap %d"):format(Led(), gold))
STATE.log = { { header = "Bosque de Elwynn" }, A, B }
EVENT("QUEST_LOG_UPDATE")

-- it waits in a fight, in flight and in an instance
Stand(0.41, 0.6)
local out = {}
for _, state in ipairs({ "combat", "onTaxi", "instance" }) do
    STATE[state] = true
    Stand(0.59, 0.6)
    out[#out + 1] = Led()
    STATE[state] = false
    ADVANCE(2)
    out[#out] = out[#out] .. "->" .. Led()
    Stand(0.41, 0.6)
end
OUT("in a fight, in flight, in an instance, then after it: " .. table.concat(out, " "))

-- what you choose stays: a click on a mark (another click lets go), a quest in Blizzard's interface, your waypoint
OPEN()
local u, v = Geo.ToWorld(1429, 0.5, 0.6)
local function Mark(id)
    ZNS.Map.SetView(u * Geo.W, v * Geo.H, 6)
    FRAMES(3)
    for _, p in ipairs(PINS("quests")) do if p.questID == id then return p end end
end
Mark(B):Click("LeftButton")
Stand(0.41, 0.6, 5)
local held = Led()
Mark(B):Click("LeftButton")
ADVANCE(2)
OUT(("clicked B, standing at A: %s; clicked again: %s"):format(held, Led()))
Mark(A):Click("LeftButton")   -- (the one it leads to already: kept from now on)
Stand(0.59, 0.6, 5)
local kept = Led()
Mark(A):Click("LeftButton")
ADVANCE(2)
OUT(("clicked A as it led there, then at B: %s; clicked again: %s"):format(kept, Led()))
Lead(A)
ADVANCE(5)
local blizzard = Led()
Lead(0)
ADVANCE(2)
OUT(("A from Blizzard's interface: %s; let go: %s"):format(blizzard, Led()))
tracked, waypoint = 0, true
ADVANCE(5)
local going = Led()
waypoint = false
ADVANCE(2)
OUT(("your waypoint: %s; reached: %s"):format(going, Led()))
waypoint = true   -- (while the quest it chose is still tracked as well)
Stand(0.41, 0.6, 5)
local both = Led()
waypoint = false
ADVANCE(2)
OUT(("your waypoint beside its quest, at A: %s; reached: %s"):format(both, Led()))

-- only among the tracked quests with "Only tracked quests"
ZNS.SetOpt("trackedOnly", true)
STATE.watched = { [B] = true }
Stand(0.41, 0.6, 3)
local only = Led()
ZNS.SetOpt("trackedOnly", false)
ADVANCE(2)
OUT(("only tracked quests, at A: %s; all: %s"):format(only, Led()))

-- a quest taken when nothing is tracked (the game tracks it by itself) is not a choice of yours; nor is the one Zmap
-- chose before you logged out
ZNS.char.nearest, tracked = nil, 0
Lead(B)
EVENT("QUEST_ACCEPTED", B)
ADVANCE(3)
local taken = Led()
tracked, ZNS.char.nearest = B, B
EVENT("PLAYER_ENTERING_WORLD")
ADVANCE(3)
OUT(("B just taken, at A: %s; B chosen before logging out: %s"):format(taken, Led()))

-- in your zone alone: B is over the border in Westfall, closer than A in Elwynn
local function Border(x, seconds)   -- you stand at x of Westfall's map
    local u, v = Geo.ToWorld(1436, x, 0.45)
    STATE.player.wx, STATE.player.wy = Geo.ToYards(0, u, v)
    ADVANCE(seconds or 2)
    return C_Map.GetBestMapForUnit("player")
end
local log, elwynn = STATE.log, places
STATE.log = { { header = "Bosque de Elwynn" }, A, B }
places, westfall = { elwynn[1] }, { { questID = B, x = 0.80, y = 0.45 } }
local stub = C_Map.GetBestMapForUnit
local zone = 1429
C_Map.GetBestMapForUnit = function(unit) return unit == "player" and not STATE.instance and zone or stub(unit) end
EVENT("QUEST_LOG_UPDATE")
Border(0.85)
local anywhere = Led()
ZNS.SetOpt("gameTracks", "zone")
local once = Led()
Border(0.81, 3)
local close = Led()
zone = 1436
ADVANCE(2)
local over = Led()
inside[A] = true   -- (you stand in its area, whatever zone its mark is in)
ADVANCE(2)
local standing = Led()
inside[A] = nil
zone = 1433        -- (Redridge: none of yours)
ADVANCE(3)
OUT(("at the border in Elwynn: %s; zone only: %s at once, right beside it %s; in Westfall %s, in A's area %s; in Redridge %s"):format(
    anywhere, once, close, over, standing, Led()))
-- none there: a quest you take or choose is led to; the one taken goes when it is not of this zone, the chosen stays
Lead(B)
EVENT("QUEST_ACCEPTED", B)
local taken = Led()
ADVANCE(3)
local later = Led()
Lead(B)
ADVANCE(3)
local own = Led()
Lead(0)
zone = 1429
ADVANCE(2)
OUT(("taken in Redridge: %s, then %s; chosen: %s; let go, back in Elwynn: %s"):format(taken, later, own, Led()))
-- one the data alone places, in Elwynn and in Dun Morogh, where you stand: the golden mark leads to the one in your zone
STATE.log = { { header = "Bosque de Elwynn" }, A }
westfall, places = {}, {}
EVENT("QUEST_LOG_UPDATE")
local u, v = Geo.ToWorld(1426, 0.5, 0.5)
STATE.player.wx, STATE.player.wy = Geo.ToYards(0, u, v)
ADVANCE(2)
local led, there = Led(), ZNS.QuestMap.Closest(A).m
zone = 1426
ADVANCE(2)
OUT(("by the data alone: %s, its mark in %d; in the other zone: %s, in %d"):format(led, there, Led(), ZNS.QuestMap.Closest(A).m))
STATE.log, places, zone = log, elwynn, 1429
EVENT("QUEST_LOG_UPDATE")
C_Map.GetBestMapForUnit = stub
ZNS.SetOpt("gameTracks", "nearest")
Stand(0.41, 0.6)

-- the one it chose handed in, the next taken at once: still not a choice of yours
ZNS.char.nearest, tracked = 999999, 0
Lead(B)
EVENT("QUEST_ACCEPTED", B)
ADVANCE(3)
OUT(("handed in and B taken at once, at A: %s"):format(Led()))

-- turned off, what it chose goes; what you chose does not
ZNS.SetOpt("gameTracks", "off")
local gone = Led()
Lead(B)
ZNS.SetOpt("gameTracks", "nearest")
ZNS.SetOpt("gameTracks", "off")
local took = Led()
ZNS.SetOpt("gameTracks", "nearest")
ADVANCE(2)
Lead(B)
ADVANCE(2)
ZNS.char.nearest = nil
ZNS.SetOpt("gameTracks", "off")
OUT(("turned off: %s; after taking over B: %s; your own B: %s"):format(gone, took, Led()))
OUT(("put on the list: %d, by the clicks alone"):format(watches))
OUT("errors " .. #STATE.errors)
