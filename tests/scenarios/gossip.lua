-- A guard's directions: the place they show you (the game's flag on the city's map) is on Zmap too, with the layer of
-- Blizzard's map pin; a click sends Zmap's arrow there.
local poi   -- { m, x, y, name }: the game's flag
C_GossipInfo.GetPoiForUiMapID = function(m) return poi and poi.m == m and 7 or nil end
C_GossipInfo.GetPoiInfo = function(m, id)
    if not (poi and poi.m == m and id == 7) then return end
    return { name = poi.name, textureIndex = 5, inBattleMap = false,
        position = { GetXY = function() return poi.x, poi.y end } }
end
local Best = C_Map.GetBestMapForUnit
C_Map.GetBestMapForUnit = function(unit) if unit == "player" then return 1453 end return Best(unit) end
START()
STATE.player.wx, STATE.player.wy = -8830, 630
local Geo = ZNS.Geo
OPEN()
local su, sv = Geo.ToWorld(1453, 0.6, 0.7)
ZNS.Map.SetView(su * Geo.W, sv * Geo.H, 6)
FRAMES(3)

OUT("none: " .. #PINS("gossipPoi"))
poi = { m = 1453, x = 0.6, y = 0.7, name = "Banco de Ventormenta" }
EVENT("DYNAMIC_GOSSIP_POI_UPDATED")
FRAMES(2)
local pin = PINS("gossipPoi")[1]
OUT(("shown: %d, on the spot %s"):format(#PINS("gossipPoi"),
    tostring(pin and math.abs(pin.u - su) < 1e-6 and math.abs(pin.v - sv) < 1e-6)))
OUT("tooltip: " .. HOVER(pin))
ZNS.SetOpt("gamePin", false)
FRAMES(1)
local off = #PINS("gossipPoi")
ZNS.SetOpt("gamePin", true)
FRAMES(1)
OUT(("its layer off: %d; on: %d"):format(off, #PINS("gossipPoi")))

pin = PINS("gossipPoi")[1]
pin:Click("LeftButton")
FRAMES(2)
local active = ZNS.Waypoints.Active()
local p = active and ZNS.db.pins[active]
OUT("click: arrow to " .. (p and p.name or "nothing"))

poi = nil
EVENT("DYNAMIC_GOSSIP_POI_UPDATED")
FRAMES(2)
OUT("gone: " .. #PINS("gossipPoi"))
