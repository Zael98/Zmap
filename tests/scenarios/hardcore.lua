-- Hardcore: off a Hardcore realm nothing of it is offered, drawn or looked for; on one, the enemies dangerous at your
-- level are on the map and the minimap, and a warning comes near the worst. /zmap hardcore on | off | auto.
local realm = false   -- C_GameRules.IsHardcoreActive
C_GameRules = { IsHardcoreActive = function() return realm end }
STATE.player.level = 5
START()
local Geo, H = ZNS.Geo, ZNS.Hardcore
local lists, arounds = 0, 0   -- how often the dangers are built and looked through
local List, Around = H.List, H.Around
H.Around = function(...) arounds = arounds + 1 return Around(...) end
local function Count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local function Offered()
    local n = 0
    for _, layer in ipairs(ZNS.LAYERS) do if layer.hardcore and ZNS.LayerOffered(layer) then n = n + 1 end end
    return n
end
local function Danger(id)   -- the map's pin of an NPC, if it has one
    for _, pin in ipairs(PINS("hcDanger")) do if pin.danger.id == id then return pin end end
end
local function Listed(id)   -- its tier among the dangers at your level (nil: not one)
    for _, d in ipairs(H.List()) do if d.id == id then return d.tier end end
    return "none"
end
local function Said()   -- the prints so far that warn of a danger
    local n = 0
    for _, line in ipairs(STATE.printed) do if line:find("Peligro cerca", 1, true) then n = n + 1 end end
    return n
end
local function Stand(m, x, y)   -- the player at a place of a zone
    local u, v = Geo.ToWorld(m, x, y)
    STATE.player.wx, STATE.player.wy = Geo.ToYards(Geo.Instance(m), u, v)
end
local function OnMinimap()   -- red, orange or golden dots on the minimap
    local n = 0
    for _, f in ipairs(ZmapMinimapPins and ZmapMinimapPins.children or {}) do
        local c = f.icon and f.icon.color
        if f:IsShown() and f.icon.atlas == "WhiteCircle-RaidBlips" and c and c[1] == 1 and c[2] < 0.8 then n = n + 1 end
    end
    return n
end
local function Wait(seconds) FRAMES(math.floor(seconds / 0.25), 0.25) end

-- Elwynn Forest: the Mine Spiders (elite, 7-9) of Jasperlode Mine, the Kobold Miners (6-7) of Fargodeep Mine
local SPIDER, MINER = 43, 40
OPEN()
local u, v = Geo.ToWorld(1429, 0.61, 0.48)
ZNS.Map.SetView(u * Geo.W, v * Geo.H, 6)
FRAMES(3)
Stand(1429, 0.62, 0.479)
Wait(3)
OUT(("off a hardcore realm: active %s, layers offered %d, pins %d, warnings %d, looked through %d, on the minimap %d"):format(
    tostring(H.Active()), Offered(), #PINS("hcDanger"), Said(), arounds, OnMinimap()))
local printedBefore = #STATE.printed

-- the realm's ruleset says Hardcore (seen again with /zmap hardcore auto)
realm = true
SlashCmdList.ZMAP("hardcore auto")
FRAMES(2)
OUT(("on a hardcore realm: active %s, layers offered %d, told %s"):format(tostring(H.Active()), Offered(),
    tostring(#STATE.printed > printedBefore and STATE.printed[#STATE.printed]:find("Hardcore", 1, true) ~= nil)))
local spider = Danger(SPIDER)
OUT(("spider: %s, %s; miner at level 5: %s"):format(spider and spider.danger.tier or "none",
    spider and spider.icon.file or "?", tostring(Listed(MINER))))
OUT("tooltip: " .. HOVER(spider))
Wait(2)
OUT(("near the spiders: warnings %d, sounds made %s"):format(Said(), tostring(STATE.sounds > 0)))
Wait(10)
local again = Said()
Wait(25)   -- (past the pause between two warnings: another kind of the mine)
local later = Said()
STATE.combat = true
Stand(1429, 0.41, 0.805)   -- (nothing worst there anyway)
Wait(2)
STATE.combat = false
OUT(("still there 10 s on: warnings %d; 35 s on: %s; in combat elsewhere: %s"):format(again,
    tostring(later >= again), tostring(Said() == later)))
Stand(1429, 0.62, 0.479)
Wait(2)
OUT(("minimap: looked through %s, dots %s"):format(tostring(arounds > 0), tostring(OnMinimap() > 0)))

-- a level less: the miners are 3 above you
STATE.player.level = 4
EVENT("PLAYER_LEVEL_UP", 4)
Wait(2)
OUT(("level 4: miner %s"):format(tostring(Listed(MINER))))
-- a lot of levels more: neither, and the spiders are still elite within 3 levels
STATE.player.level = 12
EVENT("PLAYER_LEVEL_UP", 12)
Wait(2)
OUT(("level 12: spider %s, miner %s"):format(tostring(Listed(SPIDER)), tostring(Listed(MINER))))
STATE.player.level = 5
EVENT("PLAYER_LEVEL_UP", 5)
Wait(2)

-- a layer off
ZNS.SetOpt("hcDanger", false)
FRAMES(2)
OUT("layer off: pins " .. #PINS("hcDanger"))
ZNS.SetOpt("hcDanger", true)
FRAMES(2)

-- forced off on a hardcore realm, and back
SlashCmdList.ZMAP("hardcore off")
FRAMES(2)
local saidOff = Said()
Stand(1429, 0.62, 0.479)
Wait(400)   -- (more than the 5 minutes before the same enemy warns again)
OUT(("forced off: active %s, layers %d, pins %d, warnings %d"):format(tostring(H.Active()), Offered(),
    #PINS("hcDanger"), Said() - saidOff))
SlashCmdList.ZMAP("hardcore auto")
FRAMES(2)
Wait(2)
OUT(("auto again: active %s, pins %s, warned again %s"):format(tostring(H.Active()), tostring(#PINS("hcDanger") > 0),
    tostring(Said() > saidOff)))

-- forced on off a hardcore realm (to try it)
realm = false
SlashCmdList.ZMAP("hardcore on")
FRAMES(2)
OUT(("forced on: active %s, pins %s"):format(tostring(H.Active()), tostring(#PINS("hcDanger") > 0)))
SlashCmdList.ZMAP("hardcore auto")
FRAMES(2)
OUT(("auto off the realm: active %s, pins %d"):format(tostring(H.Active()), #PINS("hcDanger")))

-- the other side's capitals are left out, and your own side never counts
local inCity, friendly = 0, 0
realm = true
for _, d in ipairs(H.List()) do
    if Geo.Kind(d.m) == "city" then inCity = inCity + 1 end
    if ZNS.Npcs.Friendly(d.id) then friendly = friendly + 1 end
end
OUT(("dangers at level 5: %s; in capitals %d, of your side %d"):format(tostring(#H.List() > 100), inCity, friendly))
