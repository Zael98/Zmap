-- Dungeon and raid entrances: Forever's own, a door for each wing, and the ones the client's tables have in the wrong
-- place. The game's own list adds none we have, and hovering or clicking any of them does not fail. The levels of
-- Forever's own zones, which the client does not say.
C_EncounterJournal.GetDungeonEntrancesForMap = function(mapID)   -- (in the client's language, a little off ours)
    if mapID ~= 1437 then return {} end
    return { { position = { x = 0.47, y = 0.57 }, name = "Excavación: Los Humedales", description = "Nueva en Forever", atlasName = "Dungeon" } }
end
START()
local Geo = ZNS.Geo
local by = {}   -- [instance] = its entrances
for _, e in ipairs(ZNS.DungeonList()) do
    by[e.inst or 0] = by[e.inst or 0] or {}
    table.insert(by[e.inst or 0], e)
end
local function Yards(e, instance, x, y)
    local ex, ey = Geo.ToYards(instance, e.u, e.v)
    return math.sqrt((ex - x) ^ 2 + (ey - y) ^ 2)
end
local client = {}
for _, d in ipairs(ZNS.DUNGEONS) do client[d[1]] = d end

local out = {}
for _, inst in ipairs({ 3065, 2999, 2998, 2959, 2970, 3039, 2994, 2974, 3001 }) do
    local e = by[inst] and by[inst][1]
    out[#out + 1] = e and ("%s %s"):format(e.name, tostring(e.level)) or "?"
end
OUT("dungeons of forever: " .. table.concat(out, ", "))
OUT("in english, for DungeonJournal: " .. tostring(ZNS.Journal.EnglishName(3039)) .. ", " .. tostring(ZNS.Journal.EnglishName(109)))
OUT(("raids: hyjal %d, barrow deeps %d, naxxramas %d; raid mark %s"):format(#by[2981], #by[3052], #by[533], tostring(by[2981][1].raid)))
OUT(("the game's list: excavation site %d, its description %s, others %d"):format(#by[2998], tostring(by[2998][1].description), #(by[0] or {})))
local wings = {}
for _, e in ipairs(by[429]) do wings[#wings + 1] = e.name end
OUT("dire maul: " .. table.concat(wings, ", "))
OUT(("stratholme: gates %d, the main one where the client has it %s"):format(#by[329],
    tostring(Yards(by[329][1], 0, client[329][3], client[329][4]) < 40)))
OUT(("sunken temple: %d, off the client's place %s; uldaman: %s"):format(#by[109],
    tostring(Yards(by[109][1], 0, client[109][3], client[109][4]) > 250), by[70][1].name .. ", " .. by[70][2].name))
local levels = {}
for _, id in ipairs({ 2521, 2652, 2482, 1429 }) do levels[#levels + 1] = ("%s-%s"):format(ZNS.ZoneLevels(id)) end
OUT("zone levels: " .. table.concat(levels, ", "))

OPEN()
ZNS.Map.SetView(Geo.W / 2, Geo.H / 2, 1.5)
FRAMES(5)
local tips, clicks = 0, 0
for _, pin in ipairs(PROVIDER("dungeons").active) do
    if HOVER(pin):find(pin.entry.name, 1, true) then tips = tips + 1 end
end
for _, e in ipairs(ZNS.DungeonList()) do
    PROVIDER("dungeons"):OnClick({ entry = e }, "LeftButton")
    clicks = clicks + 1
    if ZNS.Dungeon.IsShown() then ZNS.Dungeon.Close() end
end
OUT(("hovered %s, clicked %s"):format(tostring(tips == #ZNS.DungeonList()), tostring(clicks == tips)))
OUT("errors " .. #STATE.errors)
