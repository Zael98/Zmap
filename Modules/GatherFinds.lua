-- The herbs, ore and fishing pools found: every one you gather is remembered where it was (and sent to your guild's
-- Zmap users), so what the data lacks (Forever's changes) is learned too.
local _, ns = ...
local L, Geo, Comm = ns.L, ns.Geo, ns.Comm

local SPELLS = { [2366] = "herb", [2575] = "ore" }   -- Herb Gathering, Mining (every rank has the same name)
local SAME = 0.008       -- two finds of the same name this close (share of the zone) are one node

-- a find: kind, its name, where (by default where you stand), who found it (nil: you). True if it is new.
local function Record(kind, name, mapID, x, y, by)
    if not mapID then mapID, x, y = Geo.Here() end
    if not mapID or not Geo.Kind(mapID) then return false end
    local list = ns.db.nodes[mapID]
    if not list then
        list = {}
        ns.db.nodes[mapID] = list
    end
    for _, n in ipairs(list) do
        if n.name == name and math.abs(n.x - x) < SAME and math.abs(n.y - y) < SAME then
            if not by then n.n = (n.n or 0) + 1 end
            n.t = time()
            ns.Fire("ZMAP_FINDS")
            return false
        end
    end
    list[#list + 1] = { x = x, y = y, kind = kind, name = name, n = by and 0 or 1, t = time(), by = by }
    ns.Fire("ZMAP_FINDS")
    return true, mapID, x, y
end

local gathering = {}   -- spell name (client language) -> kind
local pending          -- { kind, target, guid }

local function Learn()
    for id, kind in pairs(SPELLS) do
        local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
        if name then gathering[name] = kind end
    end
end

ns.On("PLAYER_LOGIN", Learn)

ns.On("UNIT_SPELLCAST_SENT", function(unit, target, guid, spellID)
    if unit ~= "player" then return end
    if ns.IsSecret(target, spellID) then return end
    local name = C_Spell.GetSpellName(spellID)
    local kind = name and gathering[name]
    if kind and target and target ~= "" then
        pending = { kind = kind, target = target, guid = guid }
    end
end)

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, guid)
    if unit ~= "player" or not pending then return end
    if ns.IsSecret(guid) or pending.guid ~= guid then return end
    local p = pending
    pending = nil
    local new, mapID, x, y = Record(p.kind, p.target)
    if new then Comm.ShareFind("N", p.kind, mapID, x, y, p.target) end
end)

-- Fishing pools: the data knows few of them, so each pool you fish from is learned (and shared like a herb). The loot of
-- your line comes from the pool's object (an open-water cast's from the bobber); the pool is where the line went, about
-- 16 yards ahead of you.
local BOBBER = 35591
local CAST = 16
local lastPool = 0

local function FishedFromPool()
    if not (IsFishingLoot and IsFishingLoot() and GetLootSourceInfo) then return end
    if GetTime() - lastPool < 2 then return end   -- (LOOT_READY, then LOOT_OPENED)
    local ok, guid = pcall(GetLootSourceInfo, 1)
    if not ok or type(guid) ~= "string" or ns.IsSecret(guid) then return end
    local kind, objectID = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
    objectID = tonumber(objectID)
    if kind ~= "GameObject" or not objectID or objectID == BOBBER then return end
    local px, py, instance = Geo.PlayerYards()
    local facing = Geo.Facing()
    if not px or not facing then return end
    lastPool = GetTime()
    local u, v = Geo.FromYards(instance, px + math.cos(facing) * CAST, py + math.sin(facing) * CAST)
    local mapID, x, y = Geo.ZoneAt(u, v)
    if not mapID then mapID, x, y = Geo.ZoneByRect(u, v) end
    if not mapID then return end
    local name = ns.PoolName(objectID)
    if Record("fish", name, mapID, x, y) then Comm.ShareFind("N", "fish", mapID, x, y, name) end
end
ns.On("LOOT_READY", FishedFromPool)
ns.On("LOOT_OPENED", FishedFromPool)

Comm.OnFind("N", function(who, kind, m, x, y, name)
    m, x, y = tonumber(m), tonumber(x), tonumber(y)
    if not ns.NODE_ICONS[kind] or not (m and x and y) or not name or name == "" then return end
    Record(kind, name, m, x, y, who)
end)

-- for the search: every kind of node found, by name
function ns.GatherList()
    local out = {}
    for mapID, list in pairs(ns.db.nodes) do
        for _, n in ipairs(list) do out[#out + 1] = { mapID = mapID, node = n } end
    end
    return out
end

ns.commands.borrarnodos = function()
    ns.Confirm(L.CLEAR_NODES_CONFIRM, function()
        wipe(ns.db.nodes)
        ns.Fire("ZMAP_FINDS")
    end)
end
ns.commands.clearnodes = ns.commands.borrarnodos
