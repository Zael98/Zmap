-- "Blizzard: map pin": the pin of the game's own map on Zmap: shown, put, moved, tracked, deleted, turned into one of
-- Zmap's; lent to Zmap's arrow and given back.
local tracks, said = false, 0
C_SuperTrack.IsSuperTrackingUserWaypoint = function() return tracks end
C_SuperTrack.SetSuperTrackedUserWaypoint = function(on)
    tracks, said = on, said + 1
    C_Timer.After(0, function() EVENT("SUPER_TRACKING_CHANGED") end)
end
local Set, Clear = C_Map.SetUserWaypoint, C_Map.ClearUserWaypoint   -- (the game tells of both inside the call)
local whileMapOpen = 0   -- changed in a fight with Blizzard's map open: refused to addons
local function Told()
    if STATE.combat and WorldMapFrame:IsShown() then whileMapOpen = whileMapOpen + 1 end
    EVENT("USER_WAYPOINT_UPDATED")
end
C_Map.SetUserWaypoint = function(p) Set(p) Told() return true end
C_Map.ClearUserWaypoint = function() Clear() tracks = false Told() end
START()
STATE.player.wx, STATE.player.wy = -9460, 62
local Geo, WP, L = ZNS.Geo, ZNS.Waypoints, ZNS.L
OPEN()
local cu, cv = Geo.ToWorld(1429, 0.42, 0.62)
ZNS.Map.SetView(cu * Geo.W, cv * Geo.H, 6)
FRAMES(3)

-- you, on Blizzard's map
local function Blizzard(m, x, y) C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(m, x, y)) tracks = false FRAMES(2) end
local function Count() local n = 0 for _ in pairs(ZNS.db.pins) do n = n + 1 end return n end
local function At()   -- where the game's pin is, and whether it tracks it
    local p = STATE.waypoint
    return p and ("%d %.2f %.2f%s"):format(p.uiMapID, p.position.x, p.position.y, tracks and " tracked" or "") or "none"
end
local function OnMap() return ("blizzard's %d, zmap's %d"):format(#PINS("gamePin"), #PINS("pins")) end
local function The() return PINS("gamePin")[1] end

OUT("none: " .. OnMap())
ZmapFrame.pinsButton:Click()
OUT("list without any: " .. MENU_TEXTS())
Blizzard(1429, 0.42, 0.62)
local pin = The()
OUT(("put on blizzard's map: %s, on the spot %s, %s"):format(OnMap(), tostring(math.abs(pin.u - cu) < 1e-6 and math.abs(pin.v - cv) < 1e-6),
    pin.icon.atlas))
OUT("tooltip: " .. HOVER(pin))
ZNS.SetOpt("gamePin", false)
FRAMES(1)
local off = OnMap()
ZNS.SetOpt("gamePin", true)
FRAMES(1)
OUT(("its layer off: %s; on: %s"):format(off, OnMap()))
ZNS.Map.Close()
Blizzard(1429, 0.40, 0.60)
OPEN()
OUT("moved while zmap was closed: " .. ("%.2f %.2f"):format(Geo.ToZone(1429, The().u, The().v)))

-- as on Blizzard's map: a click tracks it, Shift+click links it, Ctrl+click deletes it
The():Click("LeftButton")
FRAMES(2)
local on, atlas = At(), The().icon.atlas
The():Click("LeftButton")
FRAMES(2)
OUT(("click: %s, %s; again: %s"):format(on, atlas, At()))
STATE.shift = true
The():Click("LeftButton")
STATE.shift = false
OUT("shift click: " .. tostring(STATE.chat[#STATE.chat]))
STATE.ctrl = true
The():Click("LeftButton")
STATE.ctrl = false
FRAMES(1)
OUT(("ctrl click: %s, %s"):format(At(), OnMap()))

-- put and moved from Zmap's own menu; a quest you track stays tracked
said = 0
CLICK_MAP(cu, cv, "RightButton")
local menu = MENU_TEXTS()
PICK(L.MENU_GAME_PIN_HERE)
FRAMES(1)
local first = At()
local mu, mv = Geo.ToWorld(1429, 0.45, 0.65)
CLICK_MAP(mu, mv, "RightButton")
PICK(L.MENU_GAME_PIN_HERE)
FRAMES(1)
OUT(("put: %s; moved: %s, %s; tracking touched %d times"):format(first, At(), OnMap(), said))
OUT("map menu: " .. menu)
ZNS.SetOpt("gamePin", false)
CLICK_MAP(cu, cv, "RightButton")
OUT("offered without its layer: " .. tostring(MENU_TEXTS():find(L.MENU_GAME_PIN_HERE, 1, true) ~= nil))
ZNS.SetOpt("gamePin", true)
FRAMES(1)

-- its menu, and the list of pins
The():Click("RightButton")
OUT("menu: " .. MENU_TEXTS())
ZmapFrame.pinsButton:Click()
OUT("list: " .. (MENU_TEXTS():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
PICK(L.GAME_PIN, L.GAME_PIN_TRACK)
local byList = At()
The():Click("RightButton")
PICK(L.GAME_PIN_TO_ZMAP)
ANSWER("Guardado")
FRAMES(1)
local _, saved = next(ZNS.db.pins)
OUT(("tracked from the list: %s; turned into zmap's: %s, %s at %.2f %.2f, %s"):format(byList, At(), saved.name, saved.x, saved.y, OnMap()))

-- Zmap's arrow has the game's pin while it leads, shown once; then yours is back as it was
Blizzard(1429, 0.42, 0.62)
The():Click("LeftButton")
local id = next(ZNS.db.pins)
WP.Navigate(id)
FRAMES(2)
local leading, seen = At(), OnMap()
WP.Stop()
FRAMES(2)
OUT(("arrow: %s, %s; stopped: %s, %s"):format(leading, seen, At(), OnMap()))
C_SuperTrack.SetSuperTrackedUserWaypoint(false)
WP.Navigate(id)
local other = WP.Add(1429, 0.50, 0.70, "Otro")
WP.Navigate(other)
local second = At()
WP.Remove(other)
OUT(("from one to another: %s; that one deleted: %s"):format(second, At()))
WP.Navigate(id)
Blizzard(1429, 0.30, 0.50)
WP.Stop()
OUT("moved on blizzard's map while the arrow leads: " .. At())
WP.Navigate(id)
C_Map.ClearUserWaypoint()   -- (the game deletes it itself once you are there)
WP.Stop()
OUT("deleted by the game on arrival: " .. At())
C_Map.ClearUserWaypoint()
WP.Navigate(id)
WP.Stop()
OUT("none before: " .. At())

-- the same place, one mark: Zmap's, or with "Zmap: pins" off the game's
WP.Navigate(id)
FRAMES(1)
local both = OnMap()
ZNS.SetOpt("pins", false)
FRAMES(1)
OUT(("same place: %s; zmap's off: %s"):format(both, OnMap()))
ZNS.SetOpt("pins", true)
WP.Stop()
WP.Remove(id)
-- a map link clicked in chat sets both; deleting it takes both
Blizzard(1429, 0.42, 0.65)
SetItemRef("worldmap:1429:4200:6500", "[Map Pin Location]", "LeftButton")
FRAMES(40)
local linked = ("%s, %s"):format(At(), OnMap())
WP.Remove((next(ZNS.db.pins)))
FRAMES(1)
OUT(("chat link: %s; deleted: %s, %s"):format(linked, At(), OnMap()))
Blizzard(1429, 0.42, 0.65)
SetItemRef("worldmap:1429:4200:6500", "[Map Pin Location]", "LeftButton")
ZmapFrame.pinsButton:Click()
PICK(L.DELETE_ALL)
ANSWER(L.YES)
OUT(("all deleted: %s, pins %d"):format(At(), Count()))

-- put on the continent's map, and on a map Zmap does not have (a cave's)
local l, r, t, b = Geo.Rect(1415)
Blizzard(1415, (cu - l) / (r - l), (cv - t) / (b - t))
local continent = The() and math.abs(The().u - cu) < 1e-6 and math.abs(The().v - cv) < 1e-6
CreateVector2D = CreateVector2D or function(x, y) return { x = x, y = y } end
C_Map.GetWorldPosFromMapPos = function(m) if m == 40 then return 0, { x = -9460, y = 62 } end end
Blizzard(40, 0.5, 0.5)
local wu, wv = Geo.FromYards(0, -9460, 62)
local cave = The() and math.abs(The().u - wu) < 1e-6 and math.abs(The().v - wv) < 1e-6
Blizzard(41, 0.5, 0.5)
OUT(("on the continent's map: %s; on a cave's: %s; on one nobody knows: %s"):format(tostring(continent), tostring(cave), OnMap()))

-- in a fight: at once, but with Blizzard's map open too after it
Blizzard(1429, 0.42, 0.62)
STATE.combat = true
STATE.ctrl = true
The():Click("LeftButton")
local alone = At()
STATE.combat = false
Blizzard(1429, 0.42, 0.62)
WorldMapFrame:Show()
STATE.combat = true
The():Click("LeftButton")
STATE.ctrl = false
local during = At()
STATE.combat = false
EVENT("PLAYER_REGEN_ENABLED")
OUT(("deleted in a fight: %s; with blizzard's map open: %s, after it: %s; refused %d"):format(alone, during, At(), whileMapOpen))
WorldMapFrame:Hide()

-- the rows in the layers panel
local rows = {}
for _, w in ipairs(ALL_WIDGETS) do
    if w.kind == "Button" and w.layer and (w.layer[1] == "gamePin" or w.layer[1] == "pins") then rows[#rows + 1] = w end
end
OUT(("rows: %s | %s; %s"):format(rows[1].text:GetText(), rows[2].text:GetText(), HOVER(rows[1])))
OUT("errors " .. #STATE.errors)
