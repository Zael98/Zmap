-- Every herb and vein of the data (Data/Objects.lua), and the few fishing pools it knows, from the start: where they
-- are, their kinds, which of them the map shows. Those of the professions you have; what your skill does not reach yet
-- is greyed.
local _, ns = ...
local L, Geo = ns.L, ns.Geo
local Nodes = {}
ns.Nodes = Nodes

local ICONS = { herb = "Interface\\Icons\\INV_Misc_Herb_01", ore = "Interface\\Icons\\INV_Ore_Copper_01",
    fish = "Interface\\Icons\\Trade_Fishing" }
ns.NODE_ICONS = ICONS
local OPTION = { herb = "herbs", ore = "ore", fish = "fishPools" }
local PROFESSION = { herb = 182, ore = 186, fish = 356 }   -- skill lines: Herbalism, Mining, Fishing
local NODE = 8   -- yards: the same kind of node listed this close is one (under two IDs, or the same spot twice)

-- a node's kind: the item it gives (its name if none)
local function TypeKey(o) return o[3] and o[3] > 0 and o[3] or o[1] end

-- There are ~25,000 of them: a zone's are worked out the first time it is looked at, five numbers a node in
-- one flat list (a table per node took ~17 MB); a node's table is made only for what is drawn.
local zones    -- [uiMapID] = { object IDs with nodes there }
local packed = {}   -- [uiMapID] = { u, v, x, y, object, u, v, ... }

function Nodes.Zones()
    if zones then return zones end
    zones = {}
    for id, o in pairs(ns.OBJECTS or {}) do
        if o[2] == "herb" or o[2] == "ore" or o[2] == "fish" then
            for i = 5, #o - 1, 2 do
                local list = zones[o[i]] or {}
                zones[o[i]] = list
                if list[#list] ~= id then list[#list + 1] = id end
            end
        end
    end
    for _, list in pairs(zones) do table.sort(list) end   -- (the same node kept every time: the oldest ID)
    return zones
end

function Nodes.Of(mapID)
    local p = packed[mapID]
    if p then return p end
    local spots = {}
    for _, id in ipairs(Nodes.Zones()[mapID] or {}) do
        for _, s in ipairs(ns.Npcs.ObjectSpawns(id)) do
            if s[1] == mapID then
                s[4] = id
                spots[#spots + 1] = s
            end
        end
    end
    p = {}
    for _, s in ipairs(Geo.Thin(spots, NODE, function(s) return TypeKey(ns.OBJECTS[s[4]]) end)) do
        local u, v = Geo.ToWorld(mapID, s[2], s[3])
        p[#p + 1], p[#p + 2], p[#p + 3], p[#p + 4], p[#p + 5] = u, v, s[2], s[3], s[4]
    end
    packed[mapID] = p
    return p
end

-- one node as a table: { m, u, v, x, y, object, kind, skill, item } (into: a table to fill, kept by its pin)
function Nodes.Fill(mapID, p, i, into)
    local o = ns.OBJECTS[p[i + 4]]
    local n = into or {}
    n.m, n.u, n.v, n.x, n.y, n.object, n.kind, n.skill, n.item = mapID, p[i], p[i + 1], p[i + 2], p[i + 3], p[i + 4], o[2], o[4], o[3]
    return n
end

-- your skill in Herbalism / Mining (nil: you do not have it), and whether it is enough for what needs `skill` of it
local function Skill(kind) return ns.You.Skill(PROFESSION[kind]) end
ns.GatherSkill = Skill
function Nodes.CanGather(kind, skill) return (Skill(kind) or -1) >= skill end

-- herbs only with Herbalism and ore only with Mining, and their layer on
function Nodes.Wanted(kind)
    local option = OPTION[kind]
    if not option then return ns.Opt("herbs") end
    return ns.Opt(option) and Skill(kind) ~= nil
end

-- The kinds of herb and ore (by the item they give, its name if none), the lowest skill each needs, and which of
-- them the map shows: by default those you can gather now; each one turned on or off by itself
-- (ns.db.nodeShown[key]). The layers panel lists them.
local types, typeOf = {}, {}   -- [kind] = { { key, item, name, kind, skill }, ... } by skill; [key] = that type

local function Types(kind)
    if types[kind] then return types[kind] end
    local list = {}
    for _, o in pairs(ns.OBJECTS or {}) do
        if o[2] == kind then
            local key = TypeKey(o)
            local t = typeOf[key]
            if not t then
                t = { key = key, item = o[3], name = o[1], kind = kind, skill = o[4] }
                typeOf[key] = t
                list[#list + 1] = t
            elseif o[4] < t.skill then
                t.skill = o[4]
            end
        end
    end
    table.sort(list, function(a, b) return a.skill < b.skill or (a.skill == b.skill and a.name < b.name) end)
    types[kind] = list
    return list
end
ns.GatherTypes = Types

function ns.GatherTypeShown(t)
    local shown = ns.db.nodeShown and ns.db.nodeShown[t.key]
    if shown == nil then return Nodes.CanGather(t.kind, t.skill) end
    return shown
end

-- every type of a kind on or off at once (nil: back to those you can gather), or one type
function ns.SetGatherTypeShown(t, shown)
    ns.db.nodeShown = ns.db.nodeShown or {}
    if t.key then
        ns.db.nodeShown[t.key] = shown
    else
        for _, each in ipairs(Types(t.kind)) do ns.db.nodeShown[each.key] = shown end
    end
    ns.Fire("ZMAP_OPTION", OPTION[t.kind])
end

-- a node of the data the map shows: its profession's layer on, its type shown
function Nodes.Shown(o)
    if not Nodes.Wanted(o[2]) then return false end
    Types(o[2])
    local t = typeOf[TypeKey(o)]
    return t ~= nil and ns.GatherTypeShown(t)
end

-- the item a node gives, by its name in your language when the game has it
function ns.ItemName(item, fallback)
    local name = item and item > 0 and C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item)
    if not name and item and item > 0 and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(item) end
    return name or fallback
end

function ns.ItemIcon(item, kind)
    local icon = item and item > 0 and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)
    return icon or ICONS[kind]
end

-- a fishing pool's name in your language when the data has it
function ns.PoolName(objectID)
    local o = ns.OBJECTS and ns.OBJECTS[objectID]
    return (ns.POOL_NAMES and ns.POOL_NAMES[objectID]) or (o and o[2] == "fish" and o[1]) or L.FISH_POOL
end

--------------------------------------------------------------------------------------------------------------
-- For the gathering route and the search
--------------------------------------------------------------------------------------------------------------

-- the types of a zone you can gather now, the most there first (for the gathering route): { { type, count } }
function ns.GatherZoneTypes(mapID)
    local counts, out = {}, {}
    local p = Nodes.Of(mapID)
    for i = 1, #p, 5 do
        local o = ns.OBJECTS[p[i + 4]]
        if Nodes.CanGather(o[2], o[4]) then
            Types(o[2])
            local t = typeOf[TypeKey(o)]
            if not counts[t] then
                counts[t] = 0
                out[#out + 1] = t
            end
            counts[t] = counts[t] + 1
        end
    end
    table.sort(out, function(a, b) return counts[a] > counts[b] end)
    for i, t in ipairs(out) do out[i] = { t, counts[t] } end
    return out
end

-- the herbs and ore of the data, one entry per kind (for the search): { object, kind, item, name }
function ns.NodeKinds()
    local out, seen = {}, {}
    for id, o in pairs(ns.OBJECTS or {}) do
        if (o[2] == "herb" or o[2] == "ore") and not seen[o[3] .. o[1]] then
            seen[o[3] .. o[1]] = true
            out[#out + 1] = { object = id, kind = o[2], item = o[3], name = o[1] }
        end
    end
    return out
end

-- every spawn of a kind of node (the same item: Peacebloom, Copper...): { { mapID, x, y }, ... }, each once
function ns.NodeSpawns(item, name)
    local out = {}
    for id, o in pairs(ns.OBJECTS or {}) do
        if (o[2] == "herb" or o[2] == "ore") and (o[3] == item and item > 0 or o[1] == name) then
            for _, s in ipairs(ns.Npcs.ObjectSpawns(id)) do out[#out + 1] = s end
        end
    end
    return Geo.Thin(out, NODE)
end

-- for a gathering route: the nodes of a zone you can gather now ({ u, v } each), of some types ([key] = true) or
-- of every type (the data's and, then, those found too)
function ns.GatherSpots(mapID, keys)
    local out = {}
    local p = Nodes.Of(mapID)
    for i = 1, #p, 5 do
        local o = ns.OBJECTS[p[i + 4]]
        if Nodes.CanGather(o[2], o[4]) and (not keys or keys[TypeKey(o)]) then out[#out + 1] = { p[i], p[i + 1] } end
    end
    for _, n in ipairs(not keys and ns.db.nodes[mapID] or {}) do
        local u, v = Geo.ToWorld(mapID, n.x, n.y)
        if u and Skill(n.kind) then out[#out + 1] = { u, v } end
    end
    return out
end
