-- Small helpers every module uses: the game's secret values, who a GUID is, texts, lists, timers.
local _, ns = ...

-- Whether the game keeps a value (or either of two) secret from addons, as it does with some names, places and GUIDs in
-- fights and instances. Such a value can only be handed on: comparing it or working with it is an error.
function ns.IsSecret(a, b) return issecretvalue ~= nil and (issecretvalue(a) or issecretvalue(b)) end

-- the NPC a GUID is of (its ID); nil: not an NPC, or the game keeps it secret
function ns.NpcID(guid)
    if ns.IsSecret(guid) or not guid then return end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

function ns.HasAddon(name) return (C_AddOns.IsAddOnLoaded(name)) end

--------------------------------------------------------------------------------------------------------------
-- Texts
--------------------------------------------------------------------------------------------------------------

-- "Páramos de Poniente" -> "paramos de poniente": what the search compares
local ACCENTS = {
    ["á"] = "a", ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["ã"] = "a", ["é"] = "e", ["è"] = "e", ["ê"] = "e",
    ["ë"] = "e", ["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i", ["ó"] = "o", ["ò"] = "o", ["ô"] = "o",
    ["ö"] = "o", ["õ"] = "o", ["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ñ"] = "n", ["ç"] = "c",
    ["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ñ"] = "n", ["Ü"] = "u",
}
function ns.Fold(text)
    return (text:gsub("[\195][\128-\191]", ACCENTS):lower())
end

-- The client's language among the data's (enUS, esES, esMX): the index into the data's name lists.
local LOCALE_INDEX = { esES = 2, esMX = 3, deDE = 4, frFR = 5, ptBR = 6, itIT = 7, ruRU = 8, koKR = 9, zhCN = 10, zhTW = 11 }
function ns.Name(names)
    if not names then return "?" end
    return names[LOCALE_INDEX[GetLocale()] or 1] or names[1]
end

function ns.Coords(x, y)
    return ("%.1f, %.1f"):format(x * 100, y * 100)
end

function ns.Duration(seconds)
    seconds = math.floor(seconds + 0.5)
    local floor = math.floor
    if seconds >= 3600 then
        return ("%d:%02d:%02d"):format(floor(seconds / 3600), floor(seconds % 3600 / 60), seconds % 60)
    end
    return ("%d:%02d"):format(floor(seconds / 60), seconds % 60)
end

-- a text of the game's own interface, by its global's name (fallback: this client has none)
function ns.GameText(name, fallback)
    local text = _G[name]
    return type(text) == "string" and text ~= "" and text or fallback
end

-- a text (a link, most often) into the chat line being written, or else into a new one
function ns.InsertInChat(text)
    if not ChatFrameUtil.InsertLink(text) then ChatFrameUtil.OpenChat(text) end
end

--------------------------------------------------------------------------------------------------------------
-- Lists and timers
--------------------------------------------------------------------------------------------------------------

function ns.Count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

-- the one of a list whose fn(it) is the least, and that (the first of equals; nil from fn: it does not count)
function ns.Least(list, fn)
    local best, least
    for _, one in ipairs(list) do
        local n = fn(one)
        if n and (not least or n < least) then best, least = one, n end
    end
    return best, least
end

-- the next of a list after one of it, round and round (the first when it is not there): what a click steps through
function ns.NextOf(list, now)
    for i, v in ipairs(list) do
        if v == now then return list[i % #list + 1] end
    end
    return list[1]
end

-- The quickest way through a net of points (Dijkstra). ways(point, Way): calls Way(to, seconds, by) for each way out of
-- that point, `by` being anything about it. Returns seconds, { { from, to, seconds, by }, ... } in order; nothing: no
-- way there
function ns.Quickest(start, goal, ways)
    local best, came, done = { [start] = 0 }, {}, {}
    while true do
        local at, sofar
        for point, seconds in pairs(best) do
            if not done[point] and (not sofar or seconds < sofar) then at, sofar = point, seconds end
        end
        if not at then return end
        if at == goal then break end
        done[at] = true
        ways(at, function(to, seconds, by)
            if not best[to] or sofar + seconds < best[to] then
                best[to], came[to] = sofar + seconds, { at, to, seconds, by }
            end
        end)
    end
    local steps, at = {}, goal
    while at ~= start do
        table.insert(steps, 1, came[at])
        at = came[at][1]
    end
    return best[goal], steps
end

-- For what is called often (ZMAP_TICK, a frame's OnUpdate): a function to call with the time gone by, which calls fn
-- once every `seconds`, the first time at once.
function ns.Every(seconds, fn)
    local wait = 0
    return function(elapsed)
        wait = wait - elapsed
        if wait <= 0 then
            wait = seconds
            fn()
        end
    end
end
