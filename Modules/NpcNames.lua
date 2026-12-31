-- The NPCs' names and titles. The data's are English: Zmap learns each NPC's name in your client's language when you
-- see it (nameplates, the mouse, your target) and, a few a second in the background, by asking the game. And the NPCs
-- the data lacks, remembered where you see them.
local _, ns = ...
local Geo = ns.Geo
local N = ns.Npcs

local NPCS = ns.NPCS or {}
local IsSecret = ns.IsSecret

local function Book(field)
    local locale = GetLocale()
    ns.db[field] = ns.db[field] or {}
    ns.db[field][locale] = ns.db[field][locale] or {}
    return ns.db[field][locale]
end

local ENGLISH = { enUS = true, enGB = true }

-- an NPC the data does not place, seen close by in game (by you or a guildmate): { n, t, m, x, y, by }
function N.Seen(id) return ns.db and ns.db.seen and ns.db.seen[id] end

function N.Name(id)
    local d = NPCS[id]
    local learned = ns.db and ns.db.npcNames and ns.db.npcNames[GetLocale()]
    local seen = N.Seen(id)
    return (learned and learned[id]) or (ns.NPC_NAMES and ns.NPC_NAMES[id]) or (d and d[1]) or (seen and seen.n) or "?"
end

-- its title as the game shows it, else the data's, put in the client's language where we know how
function N.Title(id)
    local d = NPCS[id]
    local learned = ns.db and ns.db.npcTitles and ns.db.npcTitles[GetLocale()]
    local seen = N.Seen(id)
    if not d and seen then return seen.t or "" end
    local t = (learned and learned[id]) or (d and d[2]) or ""
    if t == "" or (learned and learned[id]) or ENGLISH[GetLocale()] then return t end
    return ns.TranslateTitle(t)
end

-- N.OnLearn(id), when set (the search), hears of each name learned
local function Learn(id, name, title)
    if not (id and NPCS[id]) or IsSecret(name) or not name or name == "" then return end
    local names, titles = Book("npcNames"), Book("npcTitles")
    local newTitle = not IsSecret(title) and title and title ~= "" and titles[id] ~= title
    if names[id] == name and not newTitle then return end
    names[id] = name
    if newTitle then titles[id] = title end
    if N.OnLearn then N.OnLearn(id) end
end

-- the title line ("Weapon Merchant") of a unit's (or a link's) tooltip, if it has one
local function TitleOf(data)
    local line = data and data.lines and data.lines[2]
    local text = line and line.leftText
    if IsSecret(text) or not text or text:find(LEVEL, 1, true) or text:find("%d") then return end   -- (the level's line: none)
    return text
end

function N.UnitTitle(unit)
    if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return end
    local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
    return ok and TitleOf(data) or nil
end

local function LearnUnit(unit, withTitle)
    if ENGLISH[GetLocale()] or not UnitExists(unit) or UnitIsPlayer(unit) then return end
    local id = ns.NpcID(UnitGUID(unit))
    if not id or not NPCS[id] then return end
    local title
    local titles = Book("npcTitles")
    if withTitle and titles[id] == nil then   -- (once: a tooltip's data is big)
        title = N.UnitTitle(unit)
        if not title then titles[id] = false end
    end
    Learn(id, UnitName(unit), title)
end
N.LearnUnit = LearnUnit

-- NPCs the data does not place (Warcraft DB lacks many, high-level zones most): where you see them close by,
-- your target within ~28 yards, is remembered and sent to your guild's Zmap users, so the search finds them
local function Remember(id, name, title, m, x, y, by)
    ns.db.seen = ns.db.seen or {}
    local old = ns.db.seen[id]
    if old and by and not old.by then return false end   -- (your own sighting beats a guildmate's)
    ns.db.seen[id] = { n = name, t = title, m = m, x = x, y = y, by = by }
    return not old
end

local function SeeTarget()
    if not UnitExists("target") or UnitIsPlayer("target") then return end
    if UnitIsMinion("target") or UnitIsBattlePetCompanion("target") then return end   -- (a player's, not an NPC)
    local id = ns.NpcID(UnitGUID("target"))
    if not id or NPCS[id] or IsInInstance() then return end
    -- in combat the game blocks this for whom you can't attack, and pcall doesn't stop that: not asked then
    if InCombatLockdown() and not UnitCanAttack("player", "target") then return end
    local ok, near = pcall(CheckInteractDistance, "target", 4)
    if not (ok and near) then return end
    local name = UnitName("target")
    if IsSecret(name) or not name then return end
    local m, x, y = Geo.Here()
    if not m then return end
    local title = N.UnitTitle("target")
    if Remember(id, name, title, m, x, y) then ns.Comm.ShareFind("S", id, m, x, y, name, title) end
end

ns.Comm.OnFind("S", function(who, id, m, x, y, name, title)
    id, m, x, y = tonumber(id), tonumber(m), tonumber(x), tonumber(y)
    if not (id and m and x and y and Geo.Kind(m)) or NPCS[id] or not name or name == "" then return end
    Remember(id, name, title ~= "" and title or nil, m, x, y, who)
end)

ns.On("NAME_PLATE_UNIT_ADDED", function(unit) LearnUnit(unit) end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() LearnUnit("mouseover", true) end)
ns.On("PLAYER_TARGET_CHANGED", function()
    LearnUnit("target", true)
    SeeTarget()
end)

-- for the search: the NPCs seen in game that the data lacks
function N.SeenList() return ns.db.seen or {} end

--------------------------------------------------------------------------------------------------------------
-- Asking the game for the names
--------------------------------------------------------------------------------------------------------------

-- In the background, a few a second: the game answers with names from its cache, or asks the server. What
-- the client does not have yet comes back empty the first time, so it is asked again a few seconds later,
-- once the server has answered. Two passes over everything, then only what is still missing next session.
local queue, at, pass
local retry = {}                                -- { { id, when first asked }, ... }
local stats = { asked = 0, answered = 0 }       -- this session's, for /zmap diag
function N.AskStats() return stats.asked, stats.answered, #retry, pass end

local function Query(id)
    stats.asked = stats.asked + 1
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, ("unit:Creature-0-0-0-0-%d-0000000000"):format(id))
    local line = ok and data and data.lines and data.lines[1]
    local name = line and line.leftText
    if not IsSecret(name) and name and name ~= "" and not name:find("^%?") then
        stats.answered = stats.answered + 1
        Learn(id, name, TitleOf(data))
        return true
    end
end

local function Ask()
    if InCombatLockdown() or not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return end
    local names = Book("npcNames")
    local asked, now = 0, GetTime()
    while retry[1] and now - retry[1][2] >= 3 and asked < 10 do
        local id = table.remove(retry, 1)[1]
        asked = asked + 1
        if not names[id] then Query(id) end
    end
    while asked < 10 do
        if at > #queue then
            if retry[1] then return end   -- (the last answers first)
            pass = pass + 1
            ns.db.npcAskPass = pass
            if pass > 2 then return true end   -- done for this session
            at = 1
        end
        local id = queue[at]
        at = at + 1
        ns.db.npcAskAt = at
        if not names[id] then
            asked = asked + 1
            if not Query(id) then retry[#retry + 1] = { id, now } end
        end
    end
end

ns.On("PLAYER_LOGIN", function()
    if ENGLISH[GetLocale()] then return end
    queue = {}
    local known = ns.NPC_NAMES or {}   -- (the names the data already has in your language are not asked)
    for id in pairs(NPCS) do
        if not known[id] then queue[#queue + 1] = id end
    end
    table.sort(queue)
    at = ns.db.npcAskAt or 1
    pass = ns.db.npcAskPass or 1
    if pass > 2 then   -- a new session: one more pass for what is still missing
        pass, at = 2, 1
    end
    C_Timer.After(30, function()
        local ticker
        ticker = C_Timer.NewTicker(1, function()
            if Ask() and ticker then ticker:Cancel() end
        end)
    end)
end)
