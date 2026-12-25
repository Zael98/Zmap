-- Every NPC Warcraft DB knows in Forever (Data/Npcs.lua, from tools/build_npcs.py): to find anyone by name
-- (the search marks every place they stand), the townsfolk you can use near you (Townsfolk.lua) and the
-- rares. Here, what each one is and where they stand; NpcNames.lua learns their names in your client's language,
-- NpcMarks.lua puts them on the map.
local _, ns = ...
local L, Geo = ns.L, ns.Geo
local N = {}
ns.Npcs = N

local NPCS = ns.NPCS or {}
-- the data's service flags, bit by bit (tools/build_npcs.py's SERVICES)
local SERVICES = { "innkeeper", "vendor", "repair", "trainer", "flight", "banker", "auctioneer", "stable", "spirit",
    "battlemaster", "guildbank", "mailbox" }
local PROFESSION_WORDS = { "alchemy", "blacksmith", "enchant", "engineer", "herbalis", "leatherwork", "mining",
    "skinning", "tailor", "cook", "first aid", "fishing" }

local function Has(flags, i) return math.floor(flags / 2 ^ (i - 1)) % 2 == 1 end

local TRANSMOG = "Transmogrifier"   -- (no flag of the data says so: the title does)

function N.Services(id)
    local d = NPCS[id]
    local out = {}
    if d then
        for i, s in ipairs(SERVICES) do
            if Has(d[3], i) then out[#out + 1] = s end
        end
        if d[2] == TRANSMOG then out[#out + 1] = "transmog" end
    end
    return out
end

--------------------------------------------------------------------------------------------------------------
-- Where they stand
--------------------------------------------------------------------------------------------------------------

-- a data row's spawns from its field `from` on (uiMapID, { coords per thousand }, ...): { { mapID, x, y }, ... }
local function SpawnsOf(d, from, out)
    out = out or {}
    for i = from, #d - 1, 2 do
        local mapID, coords = d[i], d[i + 1]
        if Geo.Kind(mapID) then
            for j = 1, #coords - 1, 2 do out[#out + 1] = { mapID, coords[j] / 1000, coords[j + 1] / 1000 } end
        end
    end
    return out
end

-- { { mapID, x, y }, ... } (x, y: share of that map): the data's, or where it was seen in game
function N.Spawns(id)
    local d = NPCS[id]
    if not d then
        local out, seen = {}, N.Seen(id)
        if seen and Geo.Kind(seen.m) then out[1] = { seen.m, seen.x, seen.y } end
        return out
    end
    return SpawnsOf(d, 7)
end

-- an object's (Data/Objects.lua: herbs, ore, mailboxes, a quest's chest...) spawns, same form
function N.ObjectSpawns(id)
    local d = ns.OBJECTS and ns.OBJECTS[id]
    return d and SpawnsOf(d, 5) or {}
end

-- where to mark an NPC on the map: its spawns, one mark for those a few yards apart (Geo.PLACE); the data lists
-- some at many points side by side (a patrol, the same spot seen again), each drawn its own icon otherwise
local places = {}
function N.Places(id)
    local p = places[id]
    if not p then
        p = Geo.Thin(N.Spawns(id), Geo.PLACE)
        if NPCS[id] then places[id] = p end   -- (one only seen in game may be seen elsewhere: not kept)
    end
    return p
end

-- the same for an object (a quest's chest or poster)
function N.ObjectPlaces(id) return Geo.Thin(N.ObjectSpawns(id), Geo.PLACE) end

-- the nearest to you on your continent of some spawns (else the first): mapID, x, y
function N.NearestOf(spawns)
    local pu, pv, pm = Geo.UnitPosition("player")
    local best, bd
    for _, s in ipairs(spawns) do
        if pm and Geo.Instance(s[1]) == Geo.Instance(pm) then
            local u, v = Geo.ToWorld(s[1], s[2], s[3])
            local d = (u - pu) ^ 2 + (v - pv) ^ 2
            if not bd or d < bd then best, bd = s, d end
        end
    end
    best = best or spawns[1]
    if best then return best[1], best[2], best[3] end
end

-- the spawn nearest to you on your continent (else the first): mapID, x, y
function N.Nearest(id) return N.NearestOf(N.Spawns(id)) end

-- friendly to your faction (or to both)
function N.Friendly(id)
    local d = NPCS[id]
    if not d then return false end
    local f = UnitFactionGroup("player")
    return d[4]:find(f == "Alliance" and "A" or "H", 1, true) ~= nil
end

function N.Level(id) return NPCS[id] and NPCS[id][5] or "" end
function N.Rare(id) return NPCS[id] and NPCS[id][6] % 2 == 1 end
function N.Elite(id) return NPCS[id] and NPCS[id][6] >= 2 end

-- its level and rank, in words: "Level 24  Rare elite" ("": not known)
function N.LevelText(id)
    local words, level, elite = {}, N.Level(id), N.Elite(id)
    if level ~= "" then words[1] = LEVEL .. " " .. level end
    if N.Rare(id) then words[#words + 1] = elite and L.RARE_ELITE or L.RARE elseif elite then words[#words + 1] = L.ELITE end
    return table.concat(words, "  ")
end

-- what kind of townsfolk an NPC is, by its main service (nil: none we show)
local ORDER = { "innkeeper", "banker", "auctioneer", "stable", "spirit", "trainer", "repair", "vendor" }
function N.Kind(id)
    local d = NPCS[id]
    if not d then return end
    if d[2] == TRANSMOG then return "transmog" end
    for _, kind in ipairs(ORDER) do
        for i, s in ipairs(SERVICES) do
            if s == kind and Has(d[3], i) then
                if kind == "trainer" then
                    local title = d[2]:lower()
                    for _, w in ipairs(PROFESSION_WORDS) do
                        if title:find(w, 1, true) then return "profession" end
                    end
                end
                return kind
            end
        end
    end
end

-- the townsfolk of the data friendly to you: { { id, kind, mapID, x, y }, ... } (built once)
local folk
function N.Townsfolk()
    if folk then return folk end
    folk = {}
    for id in pairs(NPCS) do
        local kind = N.Kind(id)
        if kind and N.Friendly(id) then
            for _, s in ipairs(N.Places(id)) do folk[#folk + 1] = { id = id, kind = kind, m = s[1], x = s[2], y = s[3] } end
        end
    end
    return folk
end

-- the services of an NPC, in words: "Innkeeper, Vendor"
function N.ServiceText(id)
    local out = {}
    for _, s in ipairs(N.Services(id)) do out[#out + 1] = L["SERVICE_" .. s] end
    return table.concat(out, ", ")
end
